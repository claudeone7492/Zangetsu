/// Public Appwrite configuration. These are NOT secrets — the project id and
/// endpoint ship in every Appwrite client app. Auth uses email/password
/// sessions; the server API key is never embedded here.
class Environment {
  static const String appwriteProjectId = '6a1ed44f0029b50bccde';
  static const String appwriteProjectName = 'Zangetsu';
  static const String appwritePublicEndpoint =
      'https://sgp.cloud.appwrite.io/v1';

  // Supabase project URL + anon (public) key — safe to embed, same as the
  // Appwrite project id/endpoint above. Override with --dart-define if a
  // build needs a different project (e.g. staging).
  //
  // This is the *shared* project, the same one [subscriptionUrl] points at:
  // one Supabase project, one `public` schema, an `app` column keeping the
  // tenants apart (see the *_shared_project migration). Zangetsu's own
  // project (eogwzrlfoercfwcfwlmv) is gone — NXDOMAIN — and every table the
  // app still reaches for lives in the shared one.
  static const String supabaseUrl = String.fromEnvironment(
    'SUPABASE_URL',
    defaultValue: 'https://lmjeickcvynwqsvustwq.supabase.co',
  );
  static const String supabaseAnonKey = String.fromEnvironment(
    'SUPABASE_ANON_KEY',
    defaultValue:
        'eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJpc3MiOiJzdXBhYmFzZSIsInJlZiI6ImxtamVpY2tjdnlud3FzdnVzdHdxIiwicm9sZSI6ImFub24iLCJpYXQiOjE3OTQ1OTE2MTksImV4cCI6MjExMDE2NzYxOX0.jlXh4KYsmMRHIKIPhBvkEgu1mtHGeZHNCvFwrMtaNCI',
  );

  // Subscription backend. The paywall, promo catalogue and admin console live
  // in the "Sophie" project, which is separate from the app's own project
  // above, so they get their own URL + anon key. The anon key is a public
  // client key (same class of value as [supabaseAnonKey]); every subscription
  // read and write goes through a SECURITY DEFINER RPC or an edge function, so
  // the client is never trusted for entitlement.
  static const String subscriptionUrl = String.fromEnvironment(
    'SUBSCRIPTION_URL',
    defaultValue: 'https://lmjeickcvynwqsvustwq.supabase.co',
  );
  static const String subscriptionAnonKey = String.fromEnvironment(
    'SUBSCRIPTION_ANON_KEY',
    defaultValue:
        'eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJpc3MiOiJzdXBhYmFzZSIsInJlZiI6ImxtamVpY2tjdnlud3FzdnVzdHdxIiwicm9sZSI6ImFub24iLCJpYXQiOjE3OTQ1OTE2MTksImV4cCI6MjExMDE2NzYxOX0.jlXh4KYsmMRHIKIPhBvkEgu1mtHGeZHNCvFwrMtaNCI',
  );

  // Supabase issues auth tokens; all app cloud-data sync uses the VPS.
  static const String vpsSyncUrl = String.fromEnvironment(
    'VPS_SYNC_URL',
    defaultValue: 'https://sync.zangetsu.online',
  );

  /// Where Appwrite sends the password-recovery link. Appwrite appends
  /// Password-reset landing. Supabase now drives reset (via the auth `site_url`,
  /// which points at this same page); kept for reference. Not used by the
  /// Supabase AuthCubit, which calls `resetPasswordForEmail`.
  static const String passwordResetUrl = 'https://zangetsu.online/';

  /// Base of the Zangetsu website (landing + reset + the share "open" page).
  static const String siteBaseUrl = 'https://zangetsu.online';

  /// Share links point here. The page opens the app if installed (via the
  /// [openLinkScheme] scheme below), otherwise sends the browser at the APK.
  /// It lives on [referralJoinUrl]'s domain for the same reason the invite does:
  /// a title shared into a chat has to open where [siteBaseUrl] is blocked.
  static const String siteOpenUrl = 'https://edgesenterprise.com/open/';

  /// The same page under the old domain. Share links issued before the move
  /// (and the Discord button built from them) still point here, so the payload
  /// has to stay readable or those links land nowhere.
  static const String legacySiteOpenUrl = '$siteBaseUrl/open/';

  /// Every `https://…/open/` page that can carry a shared title. App Links
  /// hands these straight to the app when the domain is verified; when it is
  /// not, the page falls back to [openLinkScheme]://[openLinkHost].
  static const List<String> openLinkSites = [siteOpenUrl, legacySiteOpenUrl];

  /// TV pairing page on the website. Used when someone opens a shared/https
  /// pair link in a browser; the page can hand off to the app via
  /// `zangetsu://pair`. App-facing TV QRs encode the deeplink directly.
  static const String sitePairUrl = '$siteBaseUrl/pair/';

  /// Where the payment gateways send the browser back after a charge. A
  /// separate, globally reachable domain because [siteBaseUrl] is blocked in
  /// some regions, which would strand the callback behind a VPN. The server
  /// receives this URL as a hint (pinned to an allowlist) and passes the same
  /// URL to the gateway, so the checkout screen intercepts exactly it.
  static const String paymentReturnUrl =
      'https://edgesenterprise.com/payment/return';

  /// Where a referral link lands: the invite page that offers the download and
  /// hands the code back with `zangetsu://referral?code=…`. It shares
  /// [paymentReturnUrl]'s domain for the same reason — a link forwarded to a
  /// stranger has to open in the regions where [siteBaseUrl] is blocked.
  static const String referralJoinUrl = 'https://edgesenterprise.com/join';

  /// The callback earlier builds and un-upgraded edge functions still use.
  /// The checkout screen watches both, so app and function can be deployed in
  /// either order without a callback that no WebView recognises.
  static const String legacyPaymentReturnUrl = '$siteBaseUrl/payment/success';

  /// The "open" page redirects to `zangetsu://open?…`; an installed app catches
  /// it (see [OpenLinkService] + the Android manifest intent-filter).
  static const String openLinkScheme = trackerRedirectScheme; // 'zangetsu'
  static const String openLinkHost = 'open';
  static const String pairLinkHost = 'pair';
  static const String referralLinkHost = 'referral';

  // Provisioned backend ids (see docs / setup).
  static const String databaseId = 'main';
  static const String mylistCollectionId = 'mylist';
  static const String historyCollectionId = 'history';
  static const String watchRoomsCollectionId = 'watch_rooms';
  static const String roomParticipantsCollectionId = 'room_participants';
  static const String roomMessagesCollectionId = 'room_messages';
  static const String avatarsBucketId = 'avatars';
  static const String backupsCollectionId = 'backups';

  // ── Tracker OAuth ──────────────────────────────────────────────────────────
  // All redirects share the zangetsu:// scheme; each has its own host with a
  // matching Android intent-filter. Client secrets are embedded where the
  // provider's token exchange requires it (MAL = PKCE, no secret; Simkl needs
  // one) — standard for these APIs and low-risk.
  static const String trackerRedirectScheme = 'zangetsu';

  // AniList — implicit grant (token in URL fragment, 1-year, no secret).
  static const String anilistClientId = '43052';
  static const String anilistRedirectHost = 'anilist-auth';
  static String get anilistRedirectUri =>
      '$trackerRedirectScheme://$anilistRedirectHost';

  // MyAnimeList — OAuth2 PKCE (plain), no client secret.
  static const String malClientId = 'ac006943589381143c4c4e54eac93a89';
  static const String malRedirectHost = 'mal-auth';
  static String get malRedirectUri =>
      '$trackerRedirectScheme://$malRedirectHost';

  // Simkl wants these on EVERY request (url params + a real User-Agent), or
  // the call is invisible in their debug log and they can't help when
  // something breaks. See https://api.simkl.org/conventions/headers.
  static const String simklAppName = 'zangetsu';
  static const String simklApiHost = 'api.simkl.com';
  static const String simklDataHost = 'data.simkl.in';

  // Simkl — OAuth2 authorization-code (needs the secret to exchange the code).
  static const String simklClientId =
      '8b847b09206ccdb0b3de4cc1293d6dd7d355821f5c179c57315da8ba9030eb53';
  static const String simklClientSecret =
      '34ba8e5ac7c8a5c27926dfdf78205e5b913de9928361cb5a243558239298c96d';
  static const String simklRedirectHost = 'simkl-auth';
  static String get simklRedirectUri =>
      '$trackerRedirectScheme://$simklRedirectHost';

  // Back-compat alias (older AniList code referenced this name).
  // ── MangaBaka ────────────────────────────────────────────────────────────
  //
  // Manga/manhwa/manhua only — no anime list, which is why `supportsReading`
  // is the one thing it answers true to.
  //
  // A PUBLIC OAuth client: no secret, PKCE (S256) instead, which is the right
  // shape for an installed app — anything shipped in the APK can be extracted.
  // Endpoints come from https://mangabaka.org/.well-known/openid-configuration
  // (the `.org` host; `api.mangabaka.org/.well-known/*` is 404). MangaBaka's
  // own API docs mention neither OAuth nor tokens, so prefer the discovery
  // document over the docs if they ever disagree.
  static const String mangabakaClientId = 'EkBIEASsBsfRvPKGevUZIcRLSdubVHPK';
  static const String mangabakaRedirectHost = 'mangabaka-auth';
  static String get mangabakaRedirectUri =>
      '$trackerRedirectScheme://$mangabakaRedirectHost';
  static const String mangabakaAuthorizeUrl =
      'https://mangabaka.org/auth/oauth2/authorize';
  static const String mangabakaTokenUrl =
      'https://mangabaka.org/auth/oauth2/token';
  static const String mangabakaRevokeUrl =
      'https://mangabaka.org/auth/oauth2/revoke';
  static const String mangabakaApi = 'https://api.mangabaka.org';

  /// `library.write` is an official scope — third-party writes are supported,
  /// not a workaround. `offline_access` is what returns a refresh token.
  /// `openid` is required by `/v1/my/profile`: with the other four granted it
  /// still answered `BAD_REQUEST: Missing required scope`, which is the OIDC
  /// identity scope missing rather than any library permission.
  static const String mangabakaScopes =
      'openid profile library.read library.write offline_access';

  static const String anilistRedirectScheme = trackerRedirectScheme;
}
