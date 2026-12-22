const multer = require('multer');
const path = require('path');
const AppError = require('../Utils/AppError');

const allowed = new Map([
  ['application/pdf', ['.pdf']],
  ['application/vnd.openxmlformats-officedocument.wordprocessingml.document', ['.docx']],
  ['image/jpeg', ['.jpg', '.jpeg']],
  ['image/png', ['.png']]
]);

function createUpload(allowedTypes, description) {
  return multer({
    storage: multer.memoryStorage(),
    limits: { fileSize: 5 * 1024 * 1024, files: 1 },
    fileFilter: (_req, file, callback) => {
      const expectedExtension = allowedTypes.get(file.mimetype);
      const actualExtension = path.extname(file.originalname).toLowerCase();
      if (!expectedExtension || !expectedExtension.includes(actualExtension)) {
        return callback(new AppError(`Only ${description} files are allowed`, 400, 'INVALID_FILE_TYPE'));
      }
      return callback(null, true);
    }
  });
}

const upload = createUpload(allowed, 'PDF, DOCX, JPG and PNG');
upload.image = createUpload(new Map([
  ['image/jpeg', ['.jpg', '.jpeg']],
  ['image/png', ['.png']]
]), 'JPG and PNG');
upload.document = createUpload(new Map([
  ['application/pdf', ['.pdf']],
  ['application/vnd.openxmlformats-officedocument.wordprocessingml.document', ['.docx']]
]), 'PDF and DOCX');

module.exports = upload;
