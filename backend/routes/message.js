const express = require('express');
const jwt = require('jsonwebtoken');
const Message = require('../models/Message');
const User = require('../models/User');
const router = express.Router();

// Middleware to verify token
const verifyToken = (req, res, next) => {
    const authHeader = req.headers['authorization'];
    const token = authHeader && authHeader.split(' ')[1];
    if (!token) return res.status(403).json({ error: 'No token provided' });

    jwt.verify(token, process.env.JWT_SECRET || 'secret_key', (err, decoded) => {
        if (err) return res.status(401).json({ error: 'Failed to authenticate' });
        req.userId = decoded.id;
        req.userRole = decoded.role;
        next();
    });
};

// Get history between two users
router.get('/:otherUserId', verifyToken, async (req, res) => {
    try {
        const history = await Message.find({
            $or: [
                { senderId: req.userId, receiverId: req.params.otherUserId },
                { senderId: req.params.otherUserId, receiverId: req.userId }
            ]
        }).sort({ timestamp: 1 });
        res.json(history);
    } catch (err) {
        res.status(500).json({ error: err.message });
    }
});

// Get conversations list with unread counts and last message
router.get('/conversations/all', verifyToken, async (req, res) => {
    try {
        const messages = await Message.find({
            $or: [{ senderId: req.userId }, { receiverId: req.userId }]
        }).sort({ timestamp: -1 });

        const conversationsMap = new Map();

        for (const m of messages) {
            const otherUserId = m.senderId.toString() === req.userId
                ? m.receiverId.toString()
                : m.senderId.toString();
            if (!conversationsMap.has(otherUserId)) {
                conversationsMap.set(otherUserId, {
                    lastMessage: m.content,
                    timestamp: m.timestamp,
                    unreadCount: 0
                });
            }
            if (m.receiverId.toString() === req.userId && !m.isRead) {
                conversationsMap.get(otherUserId).unreadCount++;
            }
        }

        const userIds = Array.from(conversationsMap.keys());
        const users = await User.find({ _id: { $in: userIds } })
            .select('firstname lastname email role');

        const result = users.map(user => ({
            ...user.toObject(),
            ...conversationsMap.get(user._id.toString())
        }));

        res.json(result);
    } catch (err) {
        res.status(500).json({ error: err.message });
    }
});

// Mark messages as read
router.patch('/read/:otherUserId', verifyToken, async (req, res) => {
    try {
        await Message.updateMany(
            { senderId: req.params.otherUserId, receiverId: req.userId, isRead: false },
            { $set: { isRead: true } }
        );
        res.json({ message: 'Messages marked as read' });
    } catch (err) {
        res.status(500).json({ error: err.message });
    }
});

module.exports = router;