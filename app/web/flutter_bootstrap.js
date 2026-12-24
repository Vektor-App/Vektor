{{flutter_js}}
{{flutter_build_config}}

// Absolute addresses: index.html is also served for paths like /a/b, and the
// CSP allows no <base>.
_flutter.loader.load({
  config: {
    assetBase: '/',
    canvasKitBaseUrl: '/canvaskit/',
    // The loader turns '/' into a relative address.
    entrypointBaseUrl: window.location.origin,
    fontFallbackBaseUrl: '/fonts/',
  },
});
