const fs = require('fs');
const path = require('path');

// Minimal ZIP creator using Node.js built-in modules
// ZIP format spec: https://pkware.cachefly.net/webdocs/casestudies/APPNOTE.TXT

function createZip(files, outputPath) {
    const buffers = [];
    const centralDir = [];
    let offset = 0;

    for (const { name, data } of files) {
        const nameBuffer = Buffer.from(name, 'utf8');

        // Local file header
        const localHeader = Buffer.alloc(30);
        localHeader.writeUInt32LE(0x04034b50, 0); // signature
        localHeader.writeUInt16LE(20, 4);          // version needed
        localHeader.writeUInt16LE(0, 6);           // flags
        localHeader.writeUInt16LE(0, 8);           // compression (stored)
        localHeader.writeUInt16LE(0, 10);          // mod time
        localHeader.writeUInt16LE(0, 12);          // mod date

        // CRC32
        const crc = crc32(data);
        localHeader.writeUInt32LE(crc, 14);
        localHeader.writeUInt32LE(data.length, 18); // compressed size
        localHeader.writeUInt32LE(data.length, 22); // uncompressed size
        localHeader.writeUInt16LE(nameBuffer.length, 26); // name length
        localHeader.writeUInt16LE(0, 28); // extra field length

        buffers.push(localHeader, nameBuffer, data);

        // Central directory entry
        const cdEntry = Buffer.alloc(46);
        cdEntry.writeUInt32LE(0x02014b50, 0);  // signature
        cdEntry.writeUInt16LE(20, 4);           // version made by
        cdEntry.writeUInt16LE(20, 6);           // version needed
        cdEntry.writeUInt16LE(0, 8);            // flags
        cdEntry.writeUInt16LE(0, 10);           // compression
        cdEntry.writeUInt16LE(0, 12);           // mod time
        cdEntry.writeUInt16LE(0, 14);           // mod date
        cdEntry.writeUInt32LE(crc, 16);
        cdEntry.writeUInt32LE(data.length, 20);
        cdEntry.writeUInt32LE(data.length, 24);
        cdEntry.writeUInt16LE(nameBuffer.length, 28);
        cdEntry.writeUInt16LE(0, 30); // extra
        cdEntry.writeUInt16LE(0, 32); // comment
        cdEntry.writeUInt16LE(0, 34); // disk
        cdEntry.writeUInt16LE(0, 36); // internal attrs
        cdEntry.writeUInt32LE(0, 38); // external attrs
        cdEntry.writeUInt32LE(offset, 42); // offset

        centralDir.push(cdEntry, nameBuffer);
        offset += 30 + nameBuffer.length + data.length;
    }

    // End of central directory
    const cdSize = centralDir.reduce((s, b) => s + b.length, 0);
    const eocd = Buffer.alloc(22);
    eocd.writeUInt32LE(0x06054b50, 0);
    eocd.writeUInt16LE(0, 4);
    eocd.writeUInt16LE(0, 6);
    eocd.writeUInt16LE(files.length, 8);
    eocd.writeUInt16LE(files.length, 10);
    eocd.writeUInt32LE(cdSize, 12);
    eocd.writeUInt32LE(offset, 16);
    eocd.writeUInt16LE(0, 20);

    const result = Buffer.concat([...buffers, ...centralDir, eocd]);
    fs.writeFileSync(outputPath, result);
    console.log('ZIP created:', outputPath, '(' + result.length + ' bytes)');
}

function crc32(buf) {
    let crc = 0xFFFFFFFF;
    for (let i = 0; i < buf.length; i++) {
        crc ^= buf[i];
        for (let j = 0; j < 8; j++) {
            crc = (crc >>> 1) ^ (crc & 1 ? 0xEDB88320 : 0);
        }
    }
    return (crc ^ 0xFFFFFFFF) >>> 0;
}

// Read the tex file and create zip
const texPath = path.join(__dirname, 'rapport_pfa.tex');
const zipPath = path.join(__dirname, 'rapport_pfa_final.zip');

const texData = fs.readFileSync(texPath);
createZip([{ name: 'rapport_pfa.tex', data: texData }], zipPath);
