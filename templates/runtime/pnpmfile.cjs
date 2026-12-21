const KEEP_WIN = /win32-x64/i;
const OTHER_PLATFORM = /(linux|darwin|macos|freebsd|android|arm64|ia32|musl|riscv|ppc64|s390x|wasm32)/i;
const PLATFORM_PREFIXES = [
  '@img/sharp-',
  '@img/sharp-libvips-',
  '@tencent-qqmail/agently-cli-',
  '@univerjs-pro/engine-formula-rust-binding-',
  '@univerjs-pro/exchange-node-binding-',
  'node-addon-require-builtin-',
  '@napi-rs/canvas-',
];
module.exports = {
  hooks: {
    readPackage(pkg) {
      const opt = pkg.optionalDependencies;
      if (opt) {
        for (const name of Object.keys(opt)) {
          const dropExplicit = name === '@deepseek-ai/dsh-cua-macos';
          const dropOther = OTHER_PLATFORM.test(name) && !KEEP_WIN.test(name);
          const dropPrefix = PLATFORM_PREFIXES.some((p) => name.startsWith(p)) && !KEEP_WIN.test(name);
          if (dropExplicit || dropOther || dropPrefix) delete opt[name];
        }
      }
      return pkg;
    },
  },
};
