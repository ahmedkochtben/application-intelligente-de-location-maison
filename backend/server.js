
const express = require('express');
const mongoose = require('mongoose');
const cors = require('cors');
const http = require('http');
const { Server } = require('socket.io');
const path = require('path');
const jwt = require('jsonwebtoken');
const bcrypt = require('bcryptjs');
require('dotenv').config();

console.log(
  'Environment Loaded. MONGO_URI:',
  process.env.MONGO_URI ? 'OK' : 'MISSING'
);

const authRoutes = require('./routes/auth');
const houseRoutes = require('./routes/house');
const messageRoutes = require('./routes/message');
const rentRoutes = require('./routes/rent');
const bookingRoutes = require('./routes/booking');
const aiChatRoutes = require('./routes/aiChatRoutes');
const Message = require('./models/Message');
const User = require('./models/User');

// Configuration CORS sécurisée
const allowedOrigins = process.env.CORS_ORIGINS
  ? process.env.CORS_ORIGINS.split(',')
  : ['http://localhost:3000'];

const corsOptions = {
  origin: (origin, callback) => {
    if (!origin || allowedOrigins.includes(origin)) {
      callback(null, true);
    } else {
      callback(new Error('Not allowed by CORS'));
    }
  },
  credentials: true,
};

const app = express();
const server = http.createServer(app);
const io = new Server(server, {
  cors: corsOptions,
});

// Middlewares
app.use(cors(corsOptions));
app.use(express.json({ limit: '10mb' }));
app.use(express.urlencoded({ extended: true }));

// Sécurité simple
app.use((req, res, next) => {
  res.setHeader('X-Content-Type-Options', 'nosniff');
  res.setHeader('X-Frame-Options', 'DENY');
  res.setHeader('X-XSS-Protection', '1; mode=block');
  next();
});

// Rate limiting simple
const rateLimit = require('express-rate-limit');
const limiter = rateLimit({
  windowMs: 15 * 60 * 1000, // 15 minutes
  max: 100, // 100 requêtes par IP
});
app.use('/api/', limiter);

// Static files - UNIQUEMENT depuis public/
app.use(express.static(path.join(__dirname, 'public')));

// === AJOUT POUR LES IMAGES UPLOADÉES ===
const uploadsPath = path.join(__dirname, 'uploads');
app.use('/uploads', express.static(uploadsPath));

// Routes API
app.use('/api/auth', authRoutes);
app.use('/api/houses', houseRoutes);
app.use('/api/messages', messageRoutes);
app.use('/api/rents', rentRoutes);
app.use('/api/bookings', bookingRoutes);
app.use('/api/ai-chat', aiChatRoutes);

// Route dynamique pour images Salakta
app.get('/api/salakta/images', (req, res) => {
  const fs = require('fs').promises;
  const pathDir = path.join(__dirname, 'public', 'salakta');

  fs.readdir(pathDir)
    .then((files) => {
      const images = files
        .filter((file) => /\.(jpg|jpeg|png|webp)$/i.test(file))
        .map(
          (file) =>
            `${req.protocol}://${req.get('host')}/salakta/${file}`
        );
      res.json(images);
    })
    .catch((err) => {
      console.error('Salakta images error:', err);
      res.status(500).json({ error: 'Cannot read images directory' });
    });
});

// Health check
app.get('/api/health', (req, res) => {
  res.json({
    status: 'OK',
    timestamp: new Date().toISOString(),
    env: process.env.NODE_ENV,
  });
});

// Socket.IO avec authentification JWT
io.use(async (socket, next) => {
  try {
    const token =
      socket.handshake.auth.token ||
      socket.handshake.headers['authorization']?.split(' ')[1];

    if (!token) {
      return next(new Error('Authentication required'));
    }

    const decoded = jwt.verify(token, process.env.JWT_SECRET || 'secret_key');
    socket.user = decoded;
    next();
  } catch (err) {
    next(new Error('Invalid token'));
  }
});

io.on('connection', (socket) => {
  const userId = socket.user?.id || socket.id;
  console.log(`[Socket] User connected: ${userId} (Role: ${socket.user?.role})`);

  // Auto-join user room
  if (socket.user?.id) {
    const userRoom = String(socket.user.id);
    socket.join(userRoom);
    console.log(`[Socket] User ${userId} joined room: ${userRoom}`);
  }

  socket.on('join', (userId) => {
    if (String(userId) === String(socket.user?.id)) {
      socket.join(String(userId));
      console.log(`[Socket] User manual join room: ${userId}`);
    }
  });

  socket.on('send_message', async (data) => {
    try {
      const { senderId, receiverId, content } = data;
      const currentUserId = String(socket.user?.id || socket.user?._id);

      console.log(`[Socket] Attempt: senderId=${senderId}, receiverId=${receiverId}, currentUserId=${currentUserId}`);

      // Vérification autorisation
      if (String(senderId) !== currentUserId) {
        console.log(`[Socket] Unauthorized! ${senderId} !== ${currentUserId}`);
        socket.emit('error', { message: `Unauthorized: You are logged in as ${currentUserId}` });
        return;
      }

      const message = new Message({
        senderId,
        receiverId,
        content: content.trim(),
      });

      await message.save();

      // Utiliser toJSON() pour éviter les références circulaires de Mongoose et sérialiser les ObjectIds
      const messageObj = message.toJSON();

      // Broadcast aux bons destinataires
      io.to(receiverId).emit('receive_message', messageObj);
      io.to(senderId).emit('message_sent', messageObj);
    } catch (err) {
      console.error('Message error:', err);
      socket.emit('error', { message: 'Failed to send message' });
    }
  });

  socket.on('disconnect', () => {
    console.log('User disconnected:', socket.user?.id || socket.id);
  });
});

// Production: Serve React build
if (process.env.NODE_ENV === 'production') {
  app.use(express.static(path.join(__dirname, 'client', 'build')));
  app.get('*', (req, res) => {
    res.sendFile(
      path.join(__dirname, 'client', 'build', 'index.html')
    );
  });
}

// 404 handler
app.use('*', (req, res) => {
  res.status(404).json({ error: 'Route not found' });
});

// Global error handler
app.use((err, req, res, next) => {
  console.error(err.stack);
  res.status(500).json({ error: 'Something went wrong!' });
});

const PORT = process.env.PORT || 5000;

// ✅ CORRECTION ICI : 127.0.0.1 + projetflutter
const MONGO_URI =
  process.env.MONGO_URI || 'mongodb://127.0.0.1:27017/projetflutter';

console.log('🔍 Using MONGO_URI:', MONGO_URI);

mongoose
  .connect(MONGO_URI, {
    useNewUrlParser: true,
    useUnifiedTopology: true,
  })
  .then(async () => {
    console.log('✅ MongoDB Connected');

    // Seed Admin sécurisé
    const adminExists = await User.findOne({ role: 'admin' });
    if (!adminExists) {
      console.log('🌱 Seeding default admin...');
      const hashedPassword = await bcrypt.hash('admin123', 12);
      const admin = new User({
        firstname: 'Admin',
        lastname: 'Menzili',
        email: 'admin@menzili.tn',
        password: hashedPassword,
        role: 'admin',
        phone: '+216 22 333 444',
        address: 'Tunis Center',
        isEmailVerified: true,
      });
      await admin.save();
      console.log('✅ Admin seeded successfully');
      console.log(
        '⚠️  Change password immediately in production!'
      );
    }

    server.listen(PORT, '0.0.0.0', () => {
      console.log(`🚀 Server running on port ${PORT}`);
      console.log(
        `📱 Health: http://localhost:${PORT}/api/health`
      );
    });
  })
  .catch((err) => {
    console.error('❌ MongoDB connection failed:', err);
    process.exit(1);
  });

// Graceful shutdown
process.on('SIGTERM', async () => {
  console.log('SIGTERM received, closing server...');
  await mongoose.connection.close();
  process.exit(0);
});
