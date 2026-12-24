import { HiRequestBody } from './HiRequestBody';
import { HiMediaType } from '../headers/HiMediaType';
import { HiUrlCodec } from '../url/HiUrlCodec';
import { HiFormBody } from './HiFormBody';

export class HiFormBodyBuilder {
  private readonly names: string[] = [];
  private readonly values: string[] = [];

  add(name: string, value: string): HiFormBodyBuilder {
    // application/x-www-form-urlencoded：'='、'&'、'+'、空格等都必须编码，无额外安全字符
    this.names.push(HiUrlCodec.formPercentEncode(name));
    this.values.push(HiUrlCodec.formPercentEncode(value));
    return this;
  }

  addEncoded(name: string, value: string): HiFormBodyBuilder {
    this.names.push(HiUrlCodec.formPercentEncode(name, true));
    this.values.push(HiUrlCodec.formPercentEncode(value, true));
    return this;
  }

  build(): HiFormBody {
    return new HiFormBody(this.names.slice(), this.values.slice());
  }
}
