// ArkTS has no JVM Class<T> token. Reuse the same key object for a given tag type.
interface HiTagSlot {
  copyValue(from: HiTagStore, to: HiTagStore): void;
}

export class HiTagKey<T> implements HiTagSlot {
  private readonly values: WeakMap<HiTagStore, T> = new WeakMap<HiTagStore, T>();

  setValue(store: HiTagStore, value: T | undefined): void {
    if (value === undefined) { this.values.delete(store); }
    else { this.values.set(store, value); }
  }

  read(store: HiTagStore): T | undefined {
    return this.values.get(store);
  }

  copyValue(from: HiTagStore, to: HiTagStore): void {
    const value: T | undefined = this.values.get(from);
    if (value !== undefined) { this.values.set(to, value); }
  }
}

export class HiTagStore {
  private readonly keys: Set<HiTagSlot> = new Set<HiTagSlot>();

  set<T>(key: HiTagKey<T>, value: T | undefined): void {
    key.setValue(this, value);
    if (value === undefined) { this.keys.delete(key); } else { this.keys.add(key); }
  }

  copy(): HiTagStore {
    const result: HiTagStore = new HiTagStore();
    this.keys.forEach((key: HiTagSlot): void => {
      key.copyValue(this, result);
      result.keys.add(key);
    });
    return result;
  }
}
