globalThis.stonecourtMatchEndpoint = new URL('/match', location.href)
  .href.replace(/^http/, 'ws');
