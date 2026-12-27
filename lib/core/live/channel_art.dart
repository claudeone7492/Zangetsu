/// Art for the channels people actually look for, checked by eye upstream:
/// each poster is the channel's official share image, each logo its Wikipedia
/// infobox image.
///
/// Ported from VyseTV's `channel_catalog.dart` (144 entries). Upstream keys
/// them by its own bundled channel ids, which this app does not share, so they
/// are matched on the channel's *name* instead — a playlist that spells it
/// "beIN SPORTS 2 AR HD" still finds the beIN art, and an imported playlist
/// gets the same logos the bundled catalogue has.
library;

/// A channel's artwork: a wide poster for cards, a logo for the guide.
class ChannelArt {
  const ChannelArt({this.logo, this.poster});

  final String? logo;
  final String? poster;

  /// What a card should show: the poster when there is one, else the logo.
  String? get best => poster ?? logo;
}

/// The catalogue, keyed by the channel's name with its spacing and
/// punctuation flattened to underscores ("bein_sports", "cartoon_network").
const Map<String, ChannelArt> kChannelArt = {
  'abc_news_au': ChannelArt(
    logo:
        'https://thumb.wikimedia.org/wikipedia/en/thumb/e/ef/ABC_News_%28Australia%29_logo.svg/960px-ABC_News_%28Australia%29_logo.svg.png',
  ),
  'abc_us': ChannelArt(
    logo:
        'https://thumb.wikimedia.org/wikipedia/commons/thumb/6/63/ABC_News_Live_logo_2021.svg/960px-ABC_News_Live_logo_2021.svg.png',
    poster:
        'https://s.abcnews.com/images/US/abc_news_default_2000x2000_update_16x9_992.jpg',
  ),
  'abu_dhabi': ChannelArt(
    logo:
        'https://thumb.wikimedia.org/wikipedia/commons/thumb/7/7a/Abu_Dhabi_Sports_logo_2023.svg/960px-Abu_Dhabi_Sports_logo_2023.svg.png',
  ),
  'acc_network': ChannelArt(
    logo:
        'https://thumb.wikimedia.org/wikipedia/commons/thumb/f/fd/ACC_Network_ESPN_logo.svg/960px-ACC_Network_ESPN_logo.svg.png',
  ),
  'aew': ChannelArt(
    logo:
        'https://thumb.wikimedia.org/wikipedia/commons/thumb/7/77/All_Elite_Wrestling_logo_2024.svg/960px-All_Elite_Wrestling_logo_2024.svg.png',
    poster:
        'https://static.wixstatic.com/media/815952_52c138f99fc048a58f72c105ef533452~mv2.jpg/v1/fill/w_1920,h_1080,al_c/815952_52c138f99fc048a58f72c105ef533452~mv2.jpg',
  ),
  'al_jazeera': ChannelArt(
    logo:
        'https://thumb.wikimedia.org/wikipedia/en/thumb/f/f2/Aljazeera_eng.svg/960px-Aljazeera_eng.svg.png',
    poster: 'https://www.aljazeera.com/images/logo_aje_social.png',
  ),
  'alarabiya': ChannelArt(
    logo:
        'https://thumb.wikimedia.org/wikipedia/commons/thumb/e/e0/Al-Arabiya_new_logo.svg/960px-Al-Arabiya_new_logo.svg.png',
  ),
  'amc': ChannelArt(
    logo:
        'https://thumb.wikimedia.org/wikipedia/commons/thumb/3/34/AMC_logo_2019.svg/960px-AMC_logo_2019.svg.png',
  ),
  'animal_planet': ChannelArt(
    logo:
        'https://thumb.wikimedia.org/wikipedia/commons/thumb/2/20/2018_Animal_Planet_logo.svg/960px-2018_Animal_Planet_logo.svg.png',
  ),
  'arena_sport': ChannelArt(
    logo: 'https://upload.wikimedia.org/wikipedia/en/8/8a/Arena_sport_logo.png',
  ),
  'bally_sports': ChannelArt(
    logo:
        'https://thumb.wikimedia.org/wikipedia/commons/thumb/9/94/FanDuel_Sports_Network_logo.svg/960px-FanDuel_Sports_Network_logo.svg.png',
  ),
  'bbc_one_uk': ChannelArt(
    logo:
        'https://thumb.wikimedia.org/wikipedia/commons/thumb/8/8b/BBC_One_logo_2021.svg/960px-BBC_One_logo_2021.svg.png',
  ),
  'bein_sports': ChannelArt(
    logo:
        'https://thumb.wikimedia.org/wikipedia/commons/thumb/d/d4/BeIN_Sports_logo_%28horizontal_version%29.svg/960px-BeIN_Sports_logo_%28horizontal_version%29.svg.png',
    poster:
        'https://mir-s3-cdn-cf.behance.net/project_modules/max_1200_webp/af6d8a15710145.56296154054e8.jpg',
  ),
  'bellator': ChannelArt(
    logo:
        'https://upload.wikimedia.org/wikipedia/en/3/32/ProfessionalFightersLeagueShieldLogo.png',
    poster:
        'https://pflmma-prod.s3.us-east-1.amazonaws.com/assets/img/base/news-thumb.jpg',
  ),
  'beout_q': ChannelArt(
    logo: 'https://upload.wikimedia.org/wikipedia/en/6/66/Supersport2012.jpg',
  ),
  'big_ten_network': ChannelArt(
    logo:
        'https://thumb.wikimedia.org/wikipedia/en/thumb/3/39/Big_Ten_Network_Logo.svg/960px-Big_Ten_Network_Logo.svg.png',
  ),
  'bloomberg': ChannelArt(
    logo:
        'https://thumb.wikimedia.org/wikipedia/commons/thumb/5/5d/New_Bloomberg_Logo.svg/960px-New_Bloomberg_Logo.svg.png',
  ),
  'boxing': ChannelArt(
    logo:
        'https://upload.wikimedia.org/wikipedia/en/c/c8/BoxNation2014Logo.png',
  ),
  'bundesliga': ChannelArt(
    logo:
        'https://thumb.wikimedia.org/wikipedia/en/thumb/d/df/Bundesliga_logo_%282017%29.svg/960px-Bundesliga_logo_%282017%29.svg.png',
    poster:
        'https://assets.bundesliga.com/placeholder/fallback-bundesliga-2026-2027.jpg?fit=1200,630',
  ),
  'canadian_news': ChannelArt(
    logo:
        'https://thumb.wikimedia.org/wikipedia/commons/thumb/d/da/2021_CPAC_logo.svg/960px-2021_CPAC_logo.svg.png',
  ),
  'canadian_premium': ChannelArt(
    logo:
        'https://thumb.wikimedia.org/wikipedia/commons/thumb/5/5c/Super_Channel_%28Canada%29_logo.svg/960px-Super_Channel_%28Canada%29_logo.svg.png',
    poster:
        'https://superchannel.ca/assets/images/superchannel-homepage-social-share-77858768e47cb7a31c3c6ab4e274a623.jpg',
  ),
  'cartoon_network': ChannelArt(
    logo:
        'https://thumb.wikimedia.org/wikipedia/commons/thumb/8/80/Cartoon_Network_2010_logo.svg/960px-Cartoon_Network_2010_logo.svg.png',
  ),
  'cbc_news': ChannelArt(
    logo:
        'https://thumb.wikimedia.org/wikipedia/commons/thumb/7/7a/CBC_News_Network_2022.svg/960px-CBC_News_Network_2022.svg.png',
    poster:
        'https://i.cbc.ca/ais/1.470050,1779228420409/full/max/0/default.jpg?im=Crop%2Crect%3D%280%2C0%2C1280%2C720%29%3B',
  ),
  'cbs_sports': ChannelArt(
    logo:
        'https://thumb.wikimedia.org/wikipedia/commons/thumb/0/04/CBS_Sports_Network_2021.svg/960px-CBS_Sports_Network_2021.svg.png',
    poster:
        'https://sportsfly.cbsistatic.com/fly-874/bundles/sportsmediacss/images/fantasy/default-article-image-large.png',
  ),
  'cbs_us': ChannelArt(
    logo:
        'https://thumb.wikimedia.org/wikipedia/commons/thumb/b/b0/CBS_News_247_logo.svg/960px-CBS_News_247_logo.svg.png',
  ),
  'cgtn': ChannelArt(
    logo:
        'https://thumb.wikimedia.org/wikipedia/commons/thumb/8/81/CGTN.svg/960px-CGTN.svg.png',
  ),
  'champions_league': ChannelArt(
    logo:
        'https://thumb.wikimedia.org/wikipedia/en/thumb/f/f5/UEFA_Champions_League.svg/960px-UEFA_Champions_League.svg.png',
  ),
  'channel4_uk': ChannelArt(
    logo:
        'https://thumb.wikimedia.org/wikipedia/en/thumb/9/9b/Channel_4_%28On_Demand%29_2023.svg/960px-Channel_4_%28On_Demand%29_2023.svg.png',
  ),
  'cheddar': ChannelArt(
    logo: 'https://upload.wikimedia.org/wikipedia/en/f/f2/Cheddar_2019.png',
  ),
  'cinemax': ChannelArt(
    logo:
        'https://thumb.wikimedia.org/wikipedia/commons/thumb/6/66/Cinemax_2016.svg/960px-Cinemax_2016.svg.png',
  ),
  'cnbc': ChannelArt(
    poster:
        'https://image.cnbcfm.com/api/v1/image/108285632-1774986309800-cnbc_versant_share.png?v=1774986411&w=1920&h=1080',
  ),
  'cnbc_us': ChannelArt(
    logo:
        'https://thumb.wikimedia.org/wikipedia/commons/thumb/b/bc/CNBC_2025.svg/960px-CNBC_2025.svg.png',
    poster:
        'https://image.cnbcfm.com/api/v1/image/108285632-1774986309800-cnbc_versant_share.png?v=1774986411&w=1920&h=1080',
  ),
  'cnn': ChannelArt(
    logo:
        'https://thumb.wikimedia.org/wikipedia/commons/thumb/9/9d/CNN_Logo_%282014%29.svg/960px-CNN_Logo_%282014%29.svg.png',
    poster:
        'https://media.cnn.com/api/v1/images/cnn/cnn-placeholder-image.jpeg',
  ),
  'copa_libertadores': ChannelArt(
    logo:
        'https://thumb.wikimedia.org/wikipedia/en/thumb/a/a1/Copa_Libertadores_logo.svg/960px-Copa_Libertadores_logo.svg.png',
  ),
  'dazn': ChannelArt(
    logo:
        'https://thumb.wikimedia.org/wikipedia/commons/thumb/0/06/DAZN_Logo_Master.svg/960px-DAZN_Logo_Master.svg.png',
  ),
  'discovery': ChannelArt(
    logo:
        'https://thumb.wikimedia.org/wikipedia/commons/thumb/2/27/Discovery_Channel_-_Logo_2019.svg/960px-Discovery_Channel_-_Logo_2019.svg.png',
  ),
  'dubai_one': ChannelArt(
    logo:
        'https://thumb.wikimedia.org/wikipedia/commons/thumb/5/55/Dubai_One_Logo.svg/960px-Dubai_One_Logo.svg.png',
  ),
  'dubai_tv': ChannelArt(
    logo:
        'https://thumb.wikimedia.org/wikipedia/commons/thumb/c/c4/Dubai_Sports_Logo.svg/960px-Dubai_Sports_Logo.svg.png',
  ),
  'espn': ChannelArt(
    logo:
        'https://thumb.wikimedia.org/wikipedia/commons/thumb/2/2f/ESPN_wordmark.svg/960px-ESPN_wordmark.svg.png',
  ),
  'espn2': ChannelArt(
    logo:
        'https://thumb.wikimedia.org/wikipedia/commons/thumb/b/bf/ESPN2_logo.svg/960px-ESPN2_logo.svg.png',
  ),
  'espn_caribbean': ChannelArt(
    logo:
        'https://thumb.wikimedia.org/wikipedia/commons/thumb/2/2f/ESPN_wordmark.svg/960px-ESPN_wordmark.svg.png',
  ),
  'espn_deportes': ChannelArt(
    logo:
        'https://thumb.wikimedia.org/wikipedia/commons/thumb/d/d5/ESPN_Deportes.svg/960px-ESPN_Deportes.svg.png',
  ),
  'espn_plus': ChannelArt(
    logo:
        'https://thumb.wikimedia.org/wikipedia/commons/thumb/8/80/ESPN_Plus.svg/960px-ESPN_Plus.svg.png',
  ),
  'espnu': ChannelArt(
    logo:
        'https://thumb.wikimedia.org/wikipedia/commons/thumb/c/ca/ESPN_U_logo.svg/960px-ESPN_U_logo.svg.png',
  ),
  'fight_network': ChannelArt(
    logo:
        'https://thumb.wikimedia.org/wikipedia/commons/thumb/9/9b/Fight_network_logo.svg/960px-Fight_network_logo.svg.png',
  ),
  'fox_deportes': ChannelArt(
    logo:
        'https://thumb.wikimedia.org/wikipedia/commons/thumb/3/3b/FOX_Deportes_logo.png/960px-FOX_Deportes_logo.png',
  ),
  'fox_news': ChannelArt(
    logo:
        'https://thumb.wikimedia.org/wikipedia/commons/thumb/6/67/Fox_News_Channel_logo.svg/960px-Fox_News_Channel_logo.svg.png',
    poster:
        'https://static.foxnews.com/static/orion/styles/img/fox-news/og/og-fox-news.png',
  ),
  'fox_news_au': ChannelArt(
    logo:
        'https://thumb.wikimedia.org/wikipedia/en/thumb/c/c8/Fox_Sports_Australia_2015_logo.svg/960px-Fox_Sports_Australia_2015_logo.svg.png',
  ),
  'fox_soccer_plus': ChannelArt(
    logo:
        'https://thumb.wikimedia.org/wikipedia/en/thumb/c/cb/Fox_Soccer_Plus_logo.svg/960px-Fox_Soccer_Plus_logo.svg.png',
    poster:
        'https://b.fssta.com/uploads/application/fscom/SiteShareImage.vresize.1200.630.high.0.png',
  ),
  'fox_sports': ChannelArt(
    logo:
        'https://thumb.wikimedia.org/wikipedia/commons/thumb/3/37/2015_Fox_Sports_1_logo.svg/960px-2015_Fox_Sports_1_logo.svg.png',
    poster:
        'https://b.fssta.com/uploads/application/fscom/SiteShareImage.vresize.1200.630.high.0.png',
  ),
  'fox_weather': ChannelArt(
    logo:
        'https://thumb.wikimedia.org/wikipedia/commons/thumb/5/53/Fox-weather-logo-stacked-color.svg/960px-Fox-weather-logo-stacked-color.svg.png',
    poster:
        'https://static.foxnews.com/static/orion/styles/img/fox-weather/og/og-fox-weather.png',
  ),
  'foxbusiness': ChannelArt(
    logo:
        'https://thumb.wikimedia.org/wikipedia/commons/thumb/9/97/Fox_Business_%282%29.svg/960px-Fox_Business_%282%29.svg.png',
    poster:
        'https://static.foxnews.com/static/orion/styles/img/fox-business/og/og-fox-business.png',
  ),
  'france24': ChannelArt(
    logo:
        'https://thumb.wikimedia.org/wikipedia/commons/thumb/c/c1/France_24_logo_%282013%29.svg/960px-France_24_logo_%282013%29.svg.png',
  ),
  'fx': ChannelArt(
    logo:
        'https://thumb.wikimedia.org/wikipedia/commons/thumb/4/4d/FX_International_logo.svg/960px-FX_International_logo.svg.png',
  ),
  'gb_news': ChannelArt(
    logo:
        'https://thumb.wikimedia.org/wikipedia/en/thumb/3/35/GB_News_Logo.svg/960px-GB_News_Logo.svg.png',
  ),
  'global_ca': ChannelArt(
    logo:
        'https://thumb.wikimedia.org/wikipedia/commons/thumb/b/b8/Global_News_%282022%29.svg/960px-Global_News_%282022%29.svg.png',
  ),
  'goltv': ChannelArt(
    logo:
        'https://thumb.wikimedia.org/wikipedia/commons/thumb/a/a3/GolTV_logo.svg/960px-GolTV_logo.svg.png',
  ),
  'hallmark': ChannelArt(
    logo:
        'https://thumb.wikimedia.org/wikipedia/commons/thumb/9/97/Hallmark_Channel_2022_logo.svg/960px-Hallmark_Channel_2022_logo.svg.png',
  ),
  'hbo': ChannelArt(
    logo:
        'https://thumb.wikimedia.org/wikipedia/commons/thumb/d/de/HBO_logo.svg/960px-HBO_logo.svg.png',
  ),
  'history': ChannelArt(
    logo:
        'https://thumb.wikimedia.org/wikipedia/commons/thumb/0/01/History_%282021%29.svg/960px-History_%282021%29.svg.png',
    poster:
        'https://res.cloudinary.com/aenetworks/image/upload/c_fill,w_1200,h_630,g_auto/dpr_auto/f_auto/q_auto:eco/v1/generic-thumb_gby2sk?_a=BAVMn6E80',
  ),
  'i24_news': ChannelArt(
    logo:
        'https://thumb.wikimedia.org/wikipedia/commons/thumb/7/79/LOGO_i24NEWS.png/960px-LOGO_i24NEWS.png',
    poster:
        'https://cdn.i24news.tv/upload/image/1352b9caa849f9325c12157cf9dfc47bc0e3c73e.png',
  ),
  'indycar': ChannelArt(
    logo:
        'https://thumb.wikimedia.org/wikipedia/en/thumb/8/83/NTT_INDYCAR_Series_logo.svg/960px-NTT_INDYCAR_Series_logo.svg.png',
    poster:
        'https://www.indycar.com/-/media/IndyCar/Content/OpenGraph/2023_NICS_OG.png?vs=1&d=20251007T172511Z',
  ),
  'kgov': ChannelArt(
    logo:
        'https://thumb.wikimedia.org/wikipedia/commons/thumb/a/a3/WABC_TV_New_2021.svg/960px-WABC_TV_New_2021.svg.png',
    poster:
        'https://cdn.abcotvs.net/abcotv/assets/news/kgo/images/logos/default_800x450.jpg',
  ),
  'kron': ChannelArt(
    logo:
        'https://thumb.wikimedia.org/wikipedia/commons/thumb/e/e4/KRON_CW_2024_%282%29.svg/960px-KRON_CW_2024_%282%29.svg.png',
  ),
  'ktvu': ChannelArt(
    poster:
        'https://images.foxtv.com/www.ktvu.com/img/1200/630/default-image.png?ve=1&tl=1',
  ),
  'la_liga': ChannelArt(
    logo:
        'https://thumb.wikimedia.org/wikipedia/commons/thumb/5/54/LaLiga_EA_Sports_2023_Vertical_Logo.svg/960px-LaLiga_EA_Sports_2023_Vertical_Logo.svg.png',
  ),
  'lbc': ChannelArt(
    logo:
        'https://thumb.wikimedia.org/wikipedia/en/thumb/4/4a/Leading_Britain%27s_Conversation_logo.svg/960px-Leading_Britain%27s_Conversation_logo.svg.png',
    poster:
        'https://images.globalplayer.com/images/746622?crop=16_9&width=1200&signature=8vgw7zB-6WyLy4oeMVAEoXnwhY8=',
  ),
  'lifetime': ChannelArt(
    logo:
        'https://thumb.wikimedia.org/wikipedia/commons/thumb/9/9c/Logo_Lifetime_2020.svg/960px-Logo_Lifetime_2020.svg.png',
  ),
  'ligue_1': ChannelArt(
    logo:
        'https://thumb.wikimedia.org/wikipedia/commons/thumb/7/7b/Logo_Ligue_1_McDonald%27s_2024.svg/960px-Logo_Ligue_1_McDonald%27s_2024.svg.png',
    poster: 'https://s3.eu-west-3.amazonaws.com/ligue1.image/l1_banner.jpg',
  ),
  'longhorn_network': ChannelArt(
    logo:
        'https://thumb.wikimedia.org/wikipedia/commons/thumb/9/93/Longhorn_Network_logo.svg/960px-Longhorn_Network_logo.svg.png',
  ),
  'marquee': ChannelArt(
    logo:
        'https://thumb.wikimedia.org/wikipedia/commons/thumb/5/56/Marquee_Sports_Network_Logo.svg/960px-Marquee_Sports_Network_Logo.svg.png',
  ),
  'match_tv': ChannelArt(
    logo:
        'https://thumb.wikimedia.org/wikipedia/commons/thumb/7/7d/MatchTV_Logo.svg/960px-MatchTV_Logo.svg.png',
  ),
  'mgm_plus': ChannelArt(
    logo:
        'https://thumb.wikimedia.org/wikipedia/commons/thumb/4/49/MGM%2B_logo.svg/960px-MGM%2B_logo.svg.png',
    poster:
        'https://www.mgmplus.com/_next/static/media/og-image.1p-ndvvwq3kwr.jpg',
  ),
  'mlb': ChannelArt(
    logo:
        'https://thumb.wikimedia.org/wikipedia/en/thumb/a/ac/MLBNetworkLogo.svg/960px-MLBNetworkLogo.svg.png',
    poster: 'https://www.mlbstatic.com/team-logos/share/mlb.jpg',
  ),
  'mls': ChannelArt(
    logo:
        'https://thumb.wikimedia.org/wikipedia/en/thumb/c/c7/Major_League_Soccer_logo.svg/960px-Major_League_Soccer_logo.svg.png',
  ),
  'motogp': ChannelArt(
    poster:
        'https://resources.motogp.pulselive.com/photo-resources/2026/06/25/7b355c7b-6a19-42be-ac53-e3cbb01f470c/MotoGP.jfif?width=1200&height=630',
  ),
  'movistar_laliga': ChannelArt(
    logo:
        'https://thumb.wikimedia.org/wikipedia/commons/thumb/1/1d/Movistar_Plus%2B_2022_logo.svg/960px-Movistar_Plus%2B_2022_logo.svg.png',
  ),
  'msg_network': ChannelArt(
    logo: 'https://upload.wikimedia.org/wikipedia/en/5/59/MSG_Network_logo.png',
  ),
  'msnbc': ChannelArt(
    logo:
        'https://thumb.wikimedia.org/wikipedia/commons/thumb/c/c2/MS_NOW_logo.svg/960px-MS_NOW_logo.svg.png',
  ),
  'nascar': ChannelArt(
    logo:
        'https://thumb.wikimedia.org/wikipedia/commons/thumb/6/67/NASCAR_logo_2017.svg/960px-NASCAR_logo_2017.svg.png',
  ),
  'nat_geo': ChannelArt(
    logo:
        'https://thumb.wikimedia.org/wikipedia/commons/thumb/f/fc/Natgeologo.svg/960px-Natgeologo.svg.png',
  ),
  'nba': ChannelArt(
    logo:
        'https://thumb.wikimedia.org/wikipedia/en/thumb/d/d2/NBA_TV.svg/960px-NBA_TV.svg.png',
    poster:
        'https://cdn.nba.com/logos/nba/fallback/NBA.Com-National-Basketball-Association.png',
  ),
  'nbc_bay_area': ChannelArt(
    poster:
        'https://media.nbcbayarea.com/2024/06/KNTV-BayBridge-night-FAST.png?resize=1200%2C675&quality=85&strip=all',
  ),
  'nbc_sports': ChannelArt(
    logo:
        'https://thumb.wikimedia.org/wikipedia/commons/thumb/0/08/NBC_Sports_2023.svg/960px-NBC_Sports_2023.svg.png',
  ),
  'nbc_us': ChannelArt(
    logo:
        'https://thumb.wikimedia.org/wikipedia/commons/thumb/7/77/NBC_News_Now_2023_%28Alt%29.svg/960px-NBC_News_Now_2023_%28Alt%29.svg.png',
    poster:
        'https://media-cldnry.s-nbcnews.com/image/upload/v1696280772/newsgroup-logos/nbcnews/social/primary-white-1680x840.png',
  ),
  'ncaa_cbb': ChannelArt(
    logo:
        'https://thumb.wikimedia.org/wikipedia/commons/thumb/2/28/March_Madness_logo.svg/960px-March_Madness_logo.svg.png',
  ),
  'ncaa_mens_cbb': ChannelArt(
    logo:
        'https://thumb.wikimedia.org/wikipedia/commons/thumb/2/28/March_Madness_logo.svg/960px-March_Madness_logo.svg.png',
    poster:
        'https://www.ncaa.com/march-madness-live/assets/images/meta-share.png',
  ),
  'ncaa_womens_cbb': ChannelArt(
    logo:
        'https://thumb.wikimedia.org/wikipedia/en/thumb/6/6c/Women%27s_March_Madness.svg/960px-Women%27s_March_Madness.svg.png',
  ),
  'nesn': ChannelArt(
    logo: 'https://upload.wikimedia.org/wikipedia/en/0/02/NESN_logo_2019.png',
  ),
  'newsmax': ChannelArt(
    logo:
        'https://thumb.wikimedia.org/wikipedia/commons/thumb/8/85/Newsmax_logo.svg/960px-Newsmax_logo.svg.png',
  ),
  'newsnation': ChannelArt(
    logo:
        'https://thumb.wikimedia.org/wikipedia/commons/thumb/4/42/NewsNation_logo.svg/960px-NewsNation_logo.svg.png',
  ),
  'newsy': ChannelArt(
    logo:
        'https://thumb.wikimedia.org/wikipedia/en/thumb/a/a0/Scripps_News_logo.svg/960px-Scripps_News_logo.svg.png',
    poster:
        'https://ewscripps.brightspotcdn.com/dims4/default/21a007e/2147483647/strip/true/crop/960x504+0+108/resize/1200x630!/quality/90/?url=http%3A%2F%2Fewscripps-brightspot.s3.amazonaws.com%2Fbd%2F5f%2F888419454d9b91ae1ce66ffa8279%2Fsn-960x720-1.png',
  ),
  'nfl': ChannelArt(
    logo:
        'https://thumb.wikimedia.org/wikipedia/en/thumb/8/8f/NFL_Network_logo.svg/960px-NFL_Network_logo.svg.png',
  ),
  'nhk_world': ChannelArt(
    logo:
        'https://thumb.wikimedia.org/wikipedia/commons/thumb/7/7b/NHK_World.svg/960px-NHK_World.svg.png',
    poster:
        'https://www3.nhk.or.jp/nhkworld/common/sns_images/nhkworld_1200x630.png',
  ),
  'nhl': ChannelArt(
    poster:
        'https://media.d3.nhle.com/image/private/t_ratio16_9-size50/v1697743790/prd/assets/nhl/logos/nhl_2568x1144.png',
  ),
  'nickelodeon': ChannelArt(
    logo:
        'https://thumb.wikimedia.org/wikipedia/commons/thumb/e/e5/Nickelodeon_2023_logo_%28outline%29.svg/960px-Nickelodeon_2023_logo_%28outline%29.svg.png',
  ),
  'one_championship': ChannelArt(
    logo:
        'https://upload.wikimedia.org/wikipedia/en/b/b0/ONE_Championship_company_logo.png',
    poster:
        'https://cdn.onefc.com/wp-content/uploads/2018/08/180727-MNL-Stadiumweb.jpg',
  ),
  'optus_sport': ChannelArt(
    logo: 'https://upload.wikimedia.org/wikipedia/en/4/47/Optus_Sport_logo.png',
  ),
  'osn': ChannelArt(
    logo:
        'https://thumb.wikimedia.org/wikipedia/commons/thumb/4/47/OSN_2020_logo.svg/960px-OSN_2020_logo.svg.png',
  ),
  'osn_movies': ChannelArt(
    logo:
        'https://thumb.wikimedia.org/wikipedia/commons/thumb/4/47/OSN_2020_logo.svg/960px-OSN_2020_logo.svg.png',
  ),
  'pac_12_network': ChannelArt(
    logo:
        'https://upload.wikimedia.org/wikipedia/en/8/85/Pac-12_Network_logo.png',
  ),
  'paramount': ChannelArt(
    logo:
        'https://thumb.wikimedia.org/wikipedia/commons/thumb/5/57/Paramount_Network_2024.svg/960px-Paramount_Network_2024.svg.png',
    poster:
        'https://images.paramount.tech/uri/mgid:arc:imageassetref:ws.paramountnetwork.com:98324c14-ed59-4403-9451-81e217730523?quality=0.7&gen=ntrn&format=jpg&width=1200&height=630&crop=true',
  ),
  'polsat_sport': ChannelArt(
    logo:
        'https://thumb.wikimedia.org/wikipedia/commons/thumb/e/e3/Polsat_Sport_1_2024.svg/960px-Polsat_Sport_1_2024.svg.png',
  ),
  'premier_league': ChannelArt(
    logo:
        'https://thumb.wikimedia.org/wikipedia/en/thumb/f/f2/Premier_League_Logo.svg/960px-Premier_League_Logo.svg.png',
  ),
  'rai_sport': ChannelArt(
    logo:
        'https://thumb.wikimedia.org/wikipedia/commons/thumb/b/b3/Rai_Sport_-_Logo_2022.svg/960px-Rai_Sport_-_Logo_2022.svg.png',
  ),
  'real_americas_voice': ChannelArt(
    logo:
        'https://thumb.wikimedia.org/wikipedia/commons/thumb/5/5c/Logo_Real_America%27s_Voice.svg/960px-Logo_Real_America%27s_Voice.svg.png',
    poster:
        'https://cdn.americasvoice.news/static/images/americas-voices-picture.jpeg',
  ),
  'rmc_sport': ChannelArt(
    logo:
        'https://thumb.wikimedia.org/wikipedia/commons/thumb/2/20/RMC_2025.svg/960px-RMC_2025.svg.png',
  ),
  'rotana': ChannelArt(
    logo:
        'https://thumb.wikimedia.org/wikipedia/commons/thumb/a/ad/Rotana_Group_Logo.svg/960px-Rotana_Group_Logo.svg.png',
    poster: 'https://rotana.net/images/slider-images/Rotana_TV.webp',
  ),
  'sec_network': ChannelArt(
    logo:
        'https://thumb.wikimedia.org/wikipedia/commons/thumb/f/fd/SEC_Network_%282024%29.svg/960px-SEC_Network_%282024%29.svg.png',
    poster:
        'https://storage.googleapis.com/secsports-prod/9cmwW4rMApQzHIMBnKxJrytFJpI5Z569Ro4OYRxC.png',
  ),
  'setanta_sports': ChannelArt(
    poster:
        'https://setantasports.com/wp-content/uploads/2025/03/logoyosat.png',
  ),
  'showtime': ChannelArt(
    logo:
        'https://thumb.wikimedia.org/wikipedia/commons/thumb/2/22/Showtime.svg/960px-Showtime.svg.png',
  ),
  'sky_atlantic': ChannelArt(
    logo:
        'https://thumb.wikimedia.org/wikipedia/commons/thumb/a/a5/Sky_Atlantic_2026.svg/960px-Sky_Atlantic_2026.svg.png',
  ),
  'sky_cinema': ChannelArt(
    logo:
        'https://upload.wikimedia.org/wikipedia/en/d/d7/Sky_Cinema_2026_Stacked_Logo.png',
  ),
  'sky_news': ChannelArt(
    logo:
        'https://thumb.wikimedia.org/wikipedia/commons/thumb/5/5d/Sky_News_2026.svg/960px-Sky_News_2026.svg.png',
  ),
  'sky_news_uk': ChannelArt(
    logo:
        'https://thumb.wikimedia.org/wikipedia/commons/thumb/5/5d/Sky_News_2026.svg/960px-Sky_News_2026.svg.png',
  ),
  'sky_sport_de': ChannelArt(
    logo:
        'https://thumb.wikimedia.org/wikipedia/en/thumb/d/de/Sky_Sport_-_2020_logo.svg/960px-Sky_Sport_-_2020_logo.svg.png',
  ),
  'sky_sport_italia': ChannelArt(
    poster:
        'https://sport.sky.it/assets/images/fe3002a460d9904efad96e7882361f17a7cc77c2/skysport/configurations/skysport_condivisione.jpg?im=Resize,width=1218',
  ),
  'sky_sports': ChannelArt(
    logo:
        'https://thumb.wikimedia.org/wikipedia/commons/thumb/9/9d/Sky_Sports_2026.svg/960px-Sky_Sports_2026.svg.png',
  ),
  'spacetoon': ChannelArt(
    logo: 'https://upload.wikimedia.org/wikipedia/en/2/2b/Spacetoon_logo.png',
  ),
  'sport_klub': ChannelArt(
    logo:
        'https://thumb.wikimedia.org/wikipedia/commons/thumb/5/54/Sportklub_Logo.svg/960px-Sportklub_Logo.svg.png',
  ),
  'sportv': ChannelArt(
    logo:
        'https://thumb.wikimedia.org/wikipedia/commons/thumb/b/b3/Logotipo_do_SporTV_%282021%29.svg/960px-Logotipo_do_SporTV_%282021%29.svg.png',
  ),
  'ssc_sports': ChannelArt(
    logo:
        'https://thumb.wikimedia.org/wikipedia/commons/thumb/2/2f/Saudi_Sports_Company_Logo.svg/960px-Saudi_Sports_Company_Logo.svg.png',
  ),
  'stadium': ChannelArt(
    logo: 'https://upload.wikimedia.org/wikipedia/en/c/c6/Stadium_new_logo.png',
  ),
  'starz': ChannelArt(
    logo:
        'https://thumb.wikimedia.org/wikipedia/commons/thumb/0/03/Starz_2022.svg/960px-Starz_2022.svg.png',
  ),
  'stv_news': ChannelArt(
    logo:
        'https://thumb.wikimedia.org/wikipedia/en/thumb/5/50/STV_logo_2014.svg/960px-STV_logo_2014.svg.png',
    poster:
        'https://news.stv.tv/wp-content/uploads/2021/03/bcfbe23dddc8774f69c08e90494dd008.jpg',
  ),
  'sundance': ChannelArt(
    logo:
        'https://thumb.wikimedia.org/wikipedia/commons/thumb/2/20/Sundance_TV_Logo.png/960px-Sundance_TV_Logo.png',
  ),
  'tcm': ChannelArt(
    logo:
        'https://thumb.wikimedia.org/wikipedia/commons/thumb/6/63/TCM_2021.svg/960px-TCM_2021.svg.png',
  ),
  'telemundo': ChannelArt(
    logo:
        'https://thumb.wikimedia.org/wikipedia/commons/thumb/6/68/Telemundo_logo_2018.svg/960px-Telemundo_logo_2018.svg.png',
  ),
  'tennis_channel': ChannelArt(
    logo:
        'https://thumb.wikimedia.org/wikipedia/commons/thumb/8/8c/Tennis_Channel_logo.svg/960px-Tennis_Channel_logo.svg.png',
  ),
  'tmc': ChannelArt(
    logo:
        'https://thumb.wikimedia.org/wikipedia/commons/thumb/4/4f/The_Movie_Channel.svg/960px-The_Movie_Channel.svg.png',
  ),
  'tudn': ChannelArt(poster: 'https://www.tudn.com/api/image/og/us'),
  'tvg': ChannelArt(
    logo:
        'https://thumb.wikimedia.org/wikipedia/commons/thumb/2/27/FanDuel_TV_logo.svg/960px-FanDuel_TV_logo.svg.png',
  ),
  'tyc_sports': ChannelArt(
    logo:
        'https://thumb.wikimedia.org/wikipedia/commons/thumb/1/1f/TyCSports2026.svg/960px-TyCSports2026.svg.png',
  ),
  'ufc': ChannelArt(
    logo:
        'https://thumb.wikimedia.org/wikipedia/commons/thumb/9/99/UFC_Fight_Pass_Logo.svg/960px-UFC_Fight_Pass_Logo.svg.png',
  ),
  'univision': ChannelArt(
    logo:
        'https://thumb.wikimedia.org/wikipedia/commons/thumb/a/af/Logo_Univision_2019.svg/960px-Logo_Univision_2019.svg.png',
  ),
  'viaplay_sports': ChannelArt(
    logo:
        'https://thumb.wikimedia.org/wikipedia/en/thumb/f/fc/Viaplay_logo.svg/960px-Viaplay_logo.svg.png',
    poster: 'https://frontend-assets.viaplay.com/sanity/viaplay_image.jpeg',
  ),
  'weather_channel': ChannelArt(
    logo:
        'https://thumb.wikimedia.org/wikipedia/commons/thumb/7/77/The_Weather_Channel_logo_2005-present.svg/960px-The_Weather_Channel_logo_2005-present.svg.png',
  ),
  'willow_cric': ChannelArt(
    logo: 'https://upload.wikimedia.org/wikipedia/en/d/d3/Willow_Cricket.PNG',
    poster:
        'https://willow-static.cricbuzz.com/a/img/v1/i1/c838439/willow.jpg?d=high&p=det',
  ),
  'world_cup': ChannelArt(
    logo:
        'https://thumb.wikimedia.org/wikipedia/commons/thumb/0/0d/FIFA_World_Cup_wordmark_%282023%29.svg/960px-FIFA_World_Cup_wordmark_%282023%29.svg.png',
  ),
  'wrc': ChannelArt(
    logo:
        'https://thumb.wikimedia.org/wikipedia/commons/thumb/9/9c/WRC.svg/960px-WRC.svg.png',
  ),
  'wsbk': ChannelArt(
    logo:
        'https://thumb.wikimedia.org/wikipedia/commons/thumb/2/2f/Superbike_World_Championship_logo_%282022%29.svg/960px-Superbike_World_Championship_logo_%282022%29.svg.png',
    poster:
        'https://resources.wsbk.pulselive.com/photo-resources/2026/07/24/60662170-62ab-49cf-91bc-4bef438bc811/WorldSBK-Main-Image.jpg?width=1200&height=630',
  ),
  'wwe': ChannelArt(
    logo:
        'https://thumb.wikimedia.org/wikipedia/commons/thumb/8/88/WWE_Network_logo.svg/960px-WWE_Network_logo.svg.png',
  ),
  'yes_network': ChannelArt(
    logo:
        'https://thumb.wikimedia.org/wikipedia/commons/thumb/b/be/YES_Network_logo.svg/960px-YES_Network_logo.svg.png',
  ),
  'ziggo_sport': ChannelArt(
    logo:
        'https://thumb.wikimedia.org/wikipedia/commons/thumb/c/c1/Ziggo_Sport_logo_2026.svg/960px-Ziggo_Sport_logo_2026.svg.png',
  ),
};

/// Longest name first, so "espn_deportes" is tried before "espn" and a
/// channel cannot be dressed as its parent network.
final List<MapEntry<String, ChannelArt>> _byLength = () {
  final keys = kChannelArt.keys.toList()
    ..sort(
      (a, b) =>
          b.replaceAll('_', '').length.compareTo(a.replaceAll('_', '').length),
    );
  return [for (final k in keys) MapEntry(k, kChannelArt[k]!)];
}();

/// Art for a channel by its display name, or null when nothing matches.
///
/// A name matches when the flattened key appears in it as whole words: "Sky
/// Sports Main Event" finds `sky_sports`, and "beIN SPORTS 2 AR HD" finds
/// `bein_sports`. Anything can appear after the key — that is what makes the
/// match work across playlists that all spell the qualifiers differently.
ChannelArt? channelArtFor(String name) {
  final haystack = ' ${flattenChannelName(name)} ';
  if (haystack.trim().isEmpty) return null;
  for (final e in _byLength) {
    final needle = ' ${e.key.replaceAll('_', ' ')} ';
    if (haystack.contains(needle)) return e.value;
  }
  return null;
}

/// The name a match is done on: lower case, accents kept, punctuation dropped
/// and runs of spacing collapsed to one space.
String flattenChannelName(String name) => name
    .toLowerCase()
    .replaceAll(RegExp(r'[^a-z0-9\u00c0-\u024f]+'), ' ')
    .trim()
    .replaceAll(RegExp(r'\s+'), ' ');
