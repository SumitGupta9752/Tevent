class AppConstants {
  AppConstants._();

  static const appName = 'Tevent';
  static const roles = <String>['EventHoster', 'Vendor', 'EventPlanner'];
  static const firstLaunchIntroSeenKey = 'first_launch_intro_seen';

  // Replace with your uploaded Cloudinary image URLs for the intro slider.
  static const introImageUrls = <String>[
    'https://res.cloudinary.com/dybruexet/image/upload/v1775337684/WhatsApp_Image_2026-04-05_at_2.26.36_AM_pyf3as.jpg',
    'https://res.cloudinary.com/dybruexet/image/upload/v1775337654/WhatsApp_Image_2026-04-05_at_2.26.33_AM_uig36c.jpg',
    'https://res.cloudinary.com/dybruexet/image/upload/v1775337588/WhatsApp_Image_2026-04-05_at_2.26.31_AM_nfsdwh.jpg',
  ];

  // Home screen visual URLs:
  // 1 top hero card (no dark overlay) + 4 scrolling promo cards (dark overlay).
  static const homeHeroImageUrl = 'https://res.cloudinary.com/dybruexet/image/upload/v1775339241/WhatsApp_Image_2026-04-05_at_2.26.35_AM_g5bbei.jpg';
  static const homePromoImageUrls = <String>[
    'https://res.cloudinary.com/dybruexet/image/upload/v1775339360/Vandhana_Shiv_Wedding_384_collage_cjarrg.jpg',
    'https://res.cloudinary.com/dybruexet/image/upload/v1775339340/WhatsApp_Image_2026-04-05_at_2.26.31_AM_1_ofjan0.jpg',
    'https://res.cloudinary.com/dybruexet/image/upload/v1775339377/WhatsApp_Image_2026-04-04_at_10.59.03_PM_lffj8v.jpg',
    'https://res.cloudinary.com/dybruexet/image/upload/v1775339391/WhatsApp_Image_2026-04-04_at_10.58.59_PM_sqo4fy.jpg',
  ];

  // Top demanding section: 3 cards x 3 images each.
  static const topDemandingImageUrls = <String>[
    'https://res.cloudinary.com/dybruexet/image/upload/v1775337588/WhatsApp_Image_2026-04-05_at_2.26.31_AM_nfsdwh.jpg',
    'https://res.cloudinary.com/dybruexet/image/upload/v1775366170/WhatsApp_Image_2026-04-04_at_10.54.34_PM_hojkmg.jpg',
    'https://res.cloudinary.com/dybruexet/image/upload/v1775366265/WhatsApp_Image_2026-04-04_at_10.56.08_PM_wbcexr.jpg',
    'https://res.cloudinary.com/dybruexet/image/upload/v1775339391/WhatsApp_Image_2026-04-04_at_10.58.59_PM_sqo4fy.jpg',
    'https://res.cloudinary.com/dybruexet/image/upload/v1775339241/WhatsApp_Image_2026-04-05_at_2.26.35_AM_g5bbei.jpg',
    'https://res.cloudinary.com/dybruexet/image/upload/v1775339360/Vandhana_Shiv_Wedding_384_collage_cjarrg.jpg',
    'https://res.cloudinary.com/dybruexet/image/upload/v1775339340/WhatsApp_Image_2026-04-05_at_2.26.31_AM_1_ofjan0.jpg',
    'https://res.cloudinary.com/dybruexet/image/upload/v1775339377/WhatsApp_Image_2026-04-04_at_10.59.03_PM_lffj8v.jpg',
    'https://res.cloudinary.com/dybruexet/image/upload/v1775366405/WhatsApp_Image_2026-04-04_at_10.59.00_PM_ed1jk2.jpg',
  ];
}
