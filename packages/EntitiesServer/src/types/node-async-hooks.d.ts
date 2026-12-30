declare module 'node:async_hooks' {
    export class AsyncLocalStorage<T> {
        public getStore(): T | undefined;
        public run<R>(store: T, callback: () => R): R;
    }
}
