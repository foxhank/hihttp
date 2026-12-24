import { HiMultipartBody } from './HiMultipartBody';
import { HiMultipartPart } from './HiMultipartBody';
import { HiRequestBody } from './HiRequestBody';
import { HiMediaType } from '../headers/HiMediaType';

export class HiMultipartBodyBuilder {
  private readonly parts: HiMultipartPart[] = [];
  private boundary: string = HiMultipartBodyBuilder.generateBoundary();
  private type: HiMediaType = HiMultipartBody.MIXED;

  private static generateBoundary(): string {
    const chars: string = 'abcdefghijklmnopqrstuvwxyz0123456789';
    let result: string = '---HiHttpBoundary';
    for (let i: number = 0; i < 32; i++) {
      result += chars[Math.floor(Math.random() * chars.length)];
    }
    return result;
  }

  setType(type: HiMediaType): HiMultipartBodyBuilder {
    if (type.type !== 'multipart') { throw new Error('multipart type required: ' + type); }
    this.type = type;
    return this;
  }

  setBoundary(boundary: string): HiMultipartBodyBuilder {
    this.boundary = boundary;
    return this;
  }

  addPart(part: HiMultipartPart): HiMultipartBodyBuilder {
    this.parts.push(part);
    return this;
  }

  addFormData(name: string, value: string): HiMultipartBodyBuilder {
    return this.addPart(HiMultipartPart.createFormData(name, value));
  }

  addFormDataWithFile(name: string, filename: string, body: HiRequestBody): HiMultipartBodyBuilder {
    return this.addPart(HiMultipartPart.createFormDataWithFile(name, filename, body));
  }

  build(): HiMultipartBody {
    if (this.parts.length === 0) { throw new Error('Multipart body must have at least one part.'); }
    // boundary 由 HiMultipartBody.contentType() 运行时拼接，避免重复
    return new HiMultipartBody(this.boundary, this.parts.slice(), this.type);
  }

}
