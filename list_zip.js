const { execSync } = require('child_process');
const fs = require('fs');
try {
    const result = execSync('tar -tf pfa_final.zip', { encoding: 'utf8' });
    fs.writeFileSync('zip_list_node.txt', result);
    console.log('done via node');
} catch (e) {
    fs.writeFileSync('zip_list_node.txt', e.toString());
}
