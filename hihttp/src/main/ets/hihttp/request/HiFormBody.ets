import { HiRequestBody } from './HiRequestBody';
import { HiMediaType } from '../headers/HiMediaType';
import { HiUrlCodec } from '../url/HiUrlCodec';

export class HiFormBody extends HiRequestBody {
  readonly encodedNames: string[] = [];
  readonly encodedValues: string[] = [];

  constructor(encodedNames: string[], encodedValues: string[]) {
    super(HiMediaType.FORM_URL_ENCODED, HiUrlCodec.utf8BytesOf(HiFormBody.content(encodedNames, encodedValues)));
    this.encodedNames = encodedNames;
    this.encodedValues = encodedValues;
  }

  size(): number {
    return this.encodedNames.length;
  }

  encodedName(index: number): string {
    if (!Number.isInteger(index) || index < 0 || index >= this.size()) { throw new Error('Index out of bounds: ' + index); }
    return this.encodedNames[index];
  }

  name(index: number): string {
    return HiUrlCodec.percentDecode(this.encodedName(index));
  }

  encodedValue(index: number): string {
    if (!Number.isInteger(index) || index < 0 || index >= this.size()) { throw new Error('Index out of bounds: ' + index); }
    return this.encodedValues[index];
  }

  value(index: number): string {
    return HiUrlCodec.percentDecode(this.encodedValue(index));
  }

  private static content(names: string[], values: string[]): string {
    const parts: string[] = [];
    for (let i: number = 0; i < names.length; i++) {
      if (i > 0) {
        parts.push('&');
      }
      parts.push(names[i]);
      parts.push('=');
      parts.push(values[i]);
    }
    return parts.join('');
  }
}
