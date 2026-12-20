/// Links that open a devotional text in the app, and the message shared with
/// them. A link names the text by its place under `resources/texts`:
/// `https://gajananmaharajsevekari.org/content/gajanan_maharaj/stotras/bavanni`.
library;

const String _webHost = 'gajananmaharajsevekari.org';
const Set<String> _webHosts = {_webHost, 'www.$_webHost'};
const String _appScheme = 'gmsevekari';
const String _linkSegment = 'content';
const String _textRoot = 'resources/texts/';
const String _textExtension = '.json';

/// One folder or file name: no dots or slashes, so a link cannot climb out of
/// the texts folder.
final RegExp _safeSegment = RegExp(r'^[A-Za-z0-9_\-]+$');

/// The link to the text at [assetPath]; null when it is not a shareable text.
Uri? contentLinkFor(String assetPath) {
  if (!assetPath.startsWith(_textRoot) || !assetPath.endsWith(_textExtension)) {
    return null;
  }
  final segments = assetPath
      .substring(_textRoot.length, assetPath.length - _textExtension.length)
      .split('/');
  return Uri.https(_webHost, [_linkSegment, ...segments].join('/'));
}

/// The text a link points to, or null when [uri] is not a content link. The
/// result only has the shape of a text path: check it against the app's
/// content before loading it.
String? assetPathFromContentLink(Uri uri) {
  final segments = _contentSegments(uri);
  if (segments == null || segments.length < 2) return null;
  if (!segments.every(_safeSegment.hasMatch)) return null;
  return '$_textRoot${segments.join('/')}$_textExtension';
}

/// The segments after `content`, for a web link or an app scheme link.
List<String>? _contentSegments(Uri uri) {
  var path = uri.pathSegments;
  if (path.isNotEmpty && path.last.isEmpty) {
    path = path.sublist(0, path.length - 1);
  }

  // gmsevekari://content/... puts `content` where a host would be.
  if (uri.scheme == _appScheme && uri.host == _linkSegment) return path;

  final isAppLink = uri.scheme == _appScheme && uri.host.isEmpty;
  final isWebLink =
      (uri.scheme == 'https' || uri.scheme == 'http') &&
      _webHosts.contains(uri.host);
  if (!isAppLink && !isWebLink) return null;
  if (path.isEmpty || path.first != _linkSegment) return null;
  return path.sublist(1);
}

/// The title, the link and the text as shown on screen, a blank line apart.
/// The link comes first so that apps which cut long messages short keep it.
String contentShareText({
  required String title,
  required String body,
  Uri? link,
}) => [
  title.trim(),
  link?.toString() ?? '',
  body.trim(),
].where((part) => part.isNotEmpty).join('\n\n');
