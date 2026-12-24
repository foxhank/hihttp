import { fileIo as fs } from '@kit.CoreFileKit';
import { HiMediaType } from '../headers/HiMediaType';
import { HiStreamingRequestBody, HiUploadSource } from './HiStreamingRequestBody';

class FileSource implements HiUploadSource {
  private readonly file: fs.File;
  private closed: boolean = false;
  private reading: boolean = false;

  constructor(path: string, size: number, modified: number) {
    this.file = fs.openSync(path, fs.OpenMode.READ_ONLY);
    try {
      const actual = fs.statSync(this.file.fd);
      if (actual.size !== size || actual.mtime !== modified || !actual.isFile()) {
        throw new Error('Upload file changed before opening');
      }
    } catch (e) {
      fs.closeSync(this.file);
      throw e instanceof Error ? e : new Error('Upload file could not be opened');
    }
  }

  async readInto(target: ArrayBuffer): Promise<number> {
    if (this.closed || this.reading) { throw new Error('File upload source is not readable'); }
    this.reading = true;
    try {
      return await fs.read(this.file.fd, target);
    } finally {
      this.reading = false;
      if (this.closed) { fs.closeSync(this.file); }
    }
  }

  close(): void {
    if (!this.closed) {
      this.closed = true;
      if (!this.reading) { fs.closeSync(this.file); }
    }
  }
}

// Only use a replayable file body while its underlying file remains unchanged.
export function fileRequestBody(path: string, type?: HiMediaType): HiStreamingRequestBody {
  const stat = fs.statSync(path);
  if (!stat.isFile()) { throw new Error('A regular upload file is required'); }
  const size: number = stat.size;
  const modified: number = stat.mtime;
  return new HiStreamingRequestBody(type, size, (): HiUploadSource => new FileSource(path, size, modified), true);
}
