import { webSocket } from '@kit.NetworkKit';
import { BusinessError } from '@kit.BasicServicesKit';
import { HiRequest } from '../request/HiRequest';
import { HiResponse } from '../response/HiResponse';
import { HiUrlCodec } from '../url/HiUrlCodec';

export interface HiWebSocketFactory {
  newWebSocket(request: HiRequest, listener: HiWebSocketListener): HiWebSocket;
}

export interface HiWebSocketListener {
  onOpen(webSocket: HiWebSocket, response: HiResponse | undefined): void;
  onMessage(webSocket: HiWebSocket, text: string): void;
  onBinaryMessage(webSocket: HiWebSocket, bytes: ArrayBuffer): void;
  onClosing(webSocket: HiWebSocket, code: number, reason: string): void;
  onClosed(webSocket: HiWebSocket, code: number, reason: string): void;
  onFailure(webSocket: HiWebSocket, error: Error, response: HiResponse | undefined): void;
}

export class HiWebSocket {
  private readonly request_: HiRequest;
  private readonly listener: HiWebSocketListener;
  private ws: webSocket.WebSocket | undefined = undefined;
  private queueSize_: number = 0;
  private closing: boolean = false;
  private ended: boolean = false;
  private canceled_: boolean = false;
  private failureDispatched_: boolean = false;

  // source 支持 HiRequest（带自定义头）或 url 字符串
  constructor(source: HiRequest | string, listener: HiWebSocketListener) {
    if (typeof source === 'string') {
      this.request_ = HiRequest.builder().urlString(source).build();
    } else {
      this.request_ = source;
    }
    if (this.request_.method !== 'GET') { throw new Error('WebSocket request must use GET'); }
    this.listener = listener;
  }

  connect(): void {
    this.ws = webSocket.createWebSocket();

    this.ws.on('open', (err: BusinessError): void => {
      if (this.canceled_ || this.ended) { return; }
      if (err) {
        this.dispatchFailure('WebSocket open error: ' + err.message);
        return;
      }
      // NetworkKit does not supply a complete handshake response in this callback.
      this.listener.onOpen(this, undefined);
    });

    this.ws.on('message', (err: BusinessError, value: string | ArrayBuffer): void => {
      if (err) {
        return;
      }
      if (this.ended || this.canceled_) { return; }
      if (typeof value === 'string') {
        this.listener.onMessage(this, value);
      } else if (value instanceof ArrayBuffer) {
        this.listener.onBinaryMessage(this, value);
      }
    });

    this.ws.on('close', (err: BusinessError, value: webSocket.CloseResult): void => {
      if (err) {
        this.dispatchFailure('WebSocket close error: ' + err.message);
        return;
      }
      if (this.ended || this.canceled_) { return; }
      this.ended = true;
      // RFC 6455 时序：关闭握手先 onClosing 再 onClosed
      this.listener.onClosing(this, value.code, value.reason);
      this.listener.onClosed(this, value.code, value.reason);
    });

    this.ws.on('error', (err: BusinessError): void => {
      this.dispatchFailure('WebSocket error: ' + err.message);
    });

    const url: string = this.request_.url.toString().replace(/^http/, 'ws');
    const headers = this.request_.headers;
    if (headers.size > 0) {
      const headerObj: Record<string, string> = {};
      for (let i: number = 0; i < headers.size; i++) {
        headerObj[headers.name(i)] = headers.value(i);
      }
      const options: webSocket.WebSocketRequestOptions = { header: headerObj };
      this.ws.connect(url, options, (err: BusinessError, value: boolean): void => {
        if (err) {
          this.dispatchFailure('WebSocket connect failed: ' + err.message);
        }
      });
    } else {
      this.ws.connect(url, (err: BusinessError, value: boolean): void => {
        if (err) {
          this.dispatchFailure('WebSocket connect failed: ' + err.message);
        }
      });
    }
  }

  // connect 回调失败与 error 事件可能双触发，保证 onFailure 只派发一次
  private dispatchFailure(message: string): void {
    if (this.failureDispatched_ || this.ended) {
      return;
    }
    this.failureDispatched_ = true;
    this.ended = true;
    this.listener.onFailure(this, new Error(message), undefined);
  }

  queueSize(): number {
    return this.queueSize_;
  }

  send(text: string): boolean {
    const ws: webSocket.WebSocket | undefined = this.ws;
    if (ws === undefined || this.closing || this.ended || this.canceled_) {
      return false;
    }
    const bytes: number = HiUrlCodec.utf8BytesOf(text).length;
    const that: HiWebSocket = this;
    if (this.queueSize_ + bytes > 16 * 1024 * 1024) { this.close(1001); return false; }
    this.queueSize_ += bytes;
    try {
      ws.send(text, (err: BusinessError): void => {
        that.queueSize_ = Math.max(0, that.queueSize_ - bytes);
        if (err) {
          that.dispatchFailure('WebSocket send failed: ' + err.message);
        }
      });
      return true;
    } catch (e) {
      this.queueSize_ = Math.max(0, this.queueSize_ - bytes);
      return false;
    }
  }

  sendBytes(bytes: ArrayBuffer): boolean {
    const ws: webSocket.WebSocket | undefined = this.ws;
    if (ws === undefined || this.closing || this.ended || this.canceled_) {
      return false;
    }
    const size: number = bytes.byteLength;
    const that: HiWebSocket = this;
    if (this.queueSize_ + size > 16 * 1024 * 1024) { this.close(1001); return false; }
    this.queueSize_ += size;
    try {
      ws.send(bytes, (err: BusinessError): void => {
        that.queueSize_ = Math.max(0, that.queueSize_ - size);
        if (err) {
          that.dispatchFailure('WebSocket send failed: ' + err.message);
        }
      });
      return true;
    } catch (e) {
      this.queueSize_ = Math.max(0, this.queueSize_ - size);
      return false;
    }
  }

  close(code: number, reason: string = ''): boolean {
    if (!Number.isInteger(code) || code < 1000 || code >= 5000 ||
      (code >= 1004 && code <= 1006) || (code >= 1015 && code <= 2999)) {
      throw new Error('Invalid WebSocket close code: ' + code);
    }
    if (HiUrlCodec.utf8BytesOf(reason).length > 123) { throw new Error('WebSocket close reason exceeds 123 bytes'); }
    if (this.ws === undefined || this.closing || this.ended || this.canceled_) { return false; }
    this.closing = true;
    const options: webSocket.WebSocketCloseOptions = { code: code, reason: reason };
    try {
      this.ws.close(options).catch((err: Error): void => { this.dispatchFailure(err.message); });
      return true;
    } catch (err) {
      this.dispatchFailure('WebSocket close failed');
      return false;
    }
  }

  request(): HiRequest {
    return this.request_;
  }

  cancel(): void {
    if (this.canceled_ || this.ended) { return; }
    this.canceled_ = true;
    if (this.ws !== undefined) {
      try {
        // NetworkKit 无 TCP 中断接口，只能以关闭握手代替。
        // 1006 保留给异常断连、禁止在网络上发送（RFC 6455 7.4.1），故用 1000。
        const options: webSocket.WebSocketCloseOptions = {
          code: 1000,
          reason: 'cancel'
        };
        this.ws.close(options).catch((): void => {});
      } catch (e) {
      }
    }
    this.dispatchFailure('Canceled');
  }

  isCanceled(): boolean {
    return this.canceled_;
  }

}
