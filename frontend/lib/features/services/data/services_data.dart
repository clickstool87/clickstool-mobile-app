import 'package:flutter/material.dart';

import '../../../core/icons/app_icons.dart';

import '../models/service_model.dart';

/// Data for all 14 services. The first 13 come from the Clicksone Figma
/// design; characters and their order match the Clicksone website's
/// "14 Specialists, One Team" section. Goldie (Fashion & Apparel) has no
/// Figma screen yet, so its packages are still empty.
const List<ServiceModel> servicesData = [
  ServiceModel(
    id: 'branding-identity',
    title: 'Branding & Brand Identity',
    icon: AppIcons.branding,
    accentColor: Color(0xFFF0714F),
    rating: 5.0,
    reviewCount: 87,
    description:
        'Build a powerful, memorable brand that resonates with your audience and stands out.',
    tags: ['Logo', 'Colors', 'Typography', 'Guidelines'],
    deliveryTime: '5-7 days',
    packages: [
      ServicePackage(
        name: 'Starter',
        details: 'Logo + 2 colors + Font',
        price: 80,
      ),
      ServicePackage(
        name: 'Business',
        details: 'Full brand kit + Guidelines',
        price: 180,
        isPopular: true,
      ),
      ServicePackage(
        name: 'Enterprise',
        details: 'Complete brand system',
        price: 350,
      ),
    ],
    characterName: 'Icon',
    characterColor: Color(0xFFFF5A36),
    characterImage: 'assets/characters/icon.jpg',
  ),
  ServiceModel(
    id: 'ui-ux-design',
    title: 'UI/UX Design',
    icon: AppIcons.uiUx,
    accentColor: Color(0xFF5B3FE0),
    rating: 4.8,
    reviewCount: 56,
    description:
        'Craft intuitive digital experiences that users love. From wireframes to polished UI.',
    tags: ['Wireframes', 'Prototypes', 'Mobile', 'Web'],
    deliveryTime: '7-10 days',
    packages: [
      ServicePackage(name: 'Basic', details: '3 screens · Mobile', price: 120),
      ServicePackage(
        name: 'Standard',
        details: '10 screens · Mobile + Web',
        price: 280,
        isPopular: true,
      ),
      ServicePackage(
        name: 'Premium',
        details: 'Full product design',
        price: 600,
      ),
    ],
    characterName: 'Nexa',
    characterColor: Color(0xFF8B5CFF),
    characterImage: 'assets/characters/nexa.jpg',
  ),
  ServiceModel(
    id: 'website-design',
    title: 'Website & Web Design',
    icon: AppIcons.website,
    accentColor: Color(0xFF5FD3A8),
    rating: 4.8,
    reviewCount: 78,
    description:
        'Beautiful, responsive websites that convert visitors into customers.',
    tags: ['Figma', 'WordPress', 'Responsive', 'E-commerce'],
    deliveryTime: '7-14 days',
    packages: [
      ServicePackage(
        name: 'Landing',
        details: '1 page · Responsive',
        price: 150,
      ),
      ServicePackage(
        name: 'Business',
        details: '5 pages · CMS ready',
        price: 400,
        isPopular: true,
      ),
      ServicePackage(
        name: 'Full',
        details: '10+ pages + E-commerce',
        price: 800,
      ),
    ],
    characterName: 'Aksel',
    characterColor: Color(0xFF2EE6D0),
    characterImage: 'assets/characters/aksel.jpg',
  ),
  ServiceModel(
    id: 'presentation-design',
    title: 'Presentation Design',
    icon: AppIcons.presentation,
    accentColor: Color(0xFFE05A7E),
    rating: 4.9,
    reviewCount: 203,
    description:
        'Transform your ideas into stunning presentations that engage and persuade any audience.',
    tags: ['Pitch Deck', 'Business', 'Investor', 'PowerPoint'],
    deliveryTime: '2-3 days',
    packages: [
      ServicePackage(name: 'Basic', details: '10 slides · 1 theme', price: 30),
      ServicePackage(
        name: 'Standard',
        details: '20 slides · Custom theme',
        price: 70,
        isPopular: true,
      ),
      ServicePackage(
        name: 'Premium',
        details: '40 slides + Animation',
        price: 150,
      ),
    ],
    characterName: 'Lyra',
    characterColor: Color(0xFFFF4FB8),
    characterImage: 'assets/characters/lyra.jpg',
  ),
  ServiceModel(
    id: 'print-publication',
    title: 'Print & Publication',
    icon: AppIcons.print,
    accentColor: Color(0xFF6A4FD8),
    rating: 4.7,
    reviewCount: 39,
    description:
        'From magazines to catalogues, professional print design that makes an impression.',
    tags: ['Brochures', 'Catalogs', 'Books', 'Magazines'],
    deliveryTime: '5-8 days',
    packages: [
      ServicePackage(
        name: 'Brochure',
        details: '4 pages · Print ready',
        price: 45,
      ),
      ServicePackage(
        name: 'Catalog',
        details: '16 pages · Full design',
        price: 120,
        isPopular: true,
      ),
      ServicePackage(name: 'Magazine', details: '32 pages + Cover', price: 280),
    ],
    characterName: 'Victor',
    characterColor: Color(0xFFA66BFF),
    characterImage: 'assets/characters/victor.jpg',
  ),
  ServiceModel(
    id: 'motion-graphics',
    title: 'Motion Graphics',
    icon: AppIcons.motion,
    accentColor: Color(0xFF9B2FE6),
    rating: 4.7,
    reviewCount: 45,
    description:
        'Bring your brand to life with captivating animations and motion graphics.',
    tags: ['After Effects', 'Animation', 'Logo', 'Promo'],
    deliveryTime: '5-7 days',
    packages: [
      ServicePackage(
        name: 'Basic',
        details: '15 sec · Logo animation',
        price: 60,
      ),
      ServicePackage(
        name: 'Standard',
        details: '30 sec · Promo video',
        price: 150,
        isPopular: true,
      ),
      ServicePackage(
        name: 'Premium',
        details: '60 sec · Full animation',
        price: 300,
      ),
    ],
    characterName: 'Ziva',
    characterColor: Color(0xFFB45CFF),
    characterImage: 'assets/characters/ziva.jpg',
  ),
  ServiceModel(
    id: 'video-multimedia',
    title: 'Video & Multimedia',
    icon: AppIcons.video,
    accentColor: Color(0xFFC8334F),
    rating: 4.8,
    reviewCount: 91,
    description:
        'Professional video editing and multimedia production for all your content needs.',
    tags: ['Premiere Pro', 'Color Grading', 'Transitions', 'YouTube'],
    deliveryTime: '3-5 days',
    packages: [
      ServicePackage(
        name: 'Basic',
        details: '3 min · Basic editing',
        price: 40,
      ),
      ServicePackage(
        name: 'Standard',
        details: '10 min · Color grading',
        price: 100,
        isPopular: true,
      ),
      ServicePackage(
        name: 'Premium',
        details: '30 min · Full production',
        price: 220,
      ),
    ],
    characterName: 'Jinpark',
    characterColor: Color(0xFFFF3D7F),
    characterImage: 'assets/characters/jinpark.jpg',
  ),
  ServiceModel(
    id: 'graphic-design',
    title: 'Graphic Design',
    icon: AppIcons.graphic,
    accentColor: Color(0xFF6A3DF5),
    rating: 4.9,
    reviewCount: 124,
    description:
        'From eye-catching posters to stunning print materials, we bring your vision to life.',
    tags: ['Posters', 'Flyers', 'Banners', 'Print'],
    deliveryTime: '2-3 days',
    packages: [
      ServicePackage(
        name: 'Basic',
        details: '2 concepts · 2 revisions · PNG',
        price: 25,
      ),
      ServicePackage(
        name: 'Standard',
        details: '4 concepts · 5 revisions · All formats',
        price: 55,
        isPopular: true,
      ),
      ServicePackage(
        name: 'Premium',
        details: 'Unlimited concepts · Source files',
        price: 120,
      ),
    ],
    characterName: 'Nero',
    characterColor: Color(0xFF9D7BFF),
    characterImage: 'assets/characters/nero.jpg',
  ),
  ServiceModel(
    id: 'illustration-art',
    title: 'Illustration & Art',
    icon: AppIcons.illustration,
    accentColor: Color(0xFF4A9AE8),
    rating: 4.9,
    reviewCount: 67,
    description:
        'Custom illustrations and digital art that tell your unique story.',
    tags: ['Custom', 'Characters', 'Icons', 'Digital Art'],
    deliveryTime: '4-6 days',
    packages: [
      ServicePackage(
        name: 'Sketch',
        details: '1 illustration · PNG',
        price: 35,
      ),
      ServicePackage(
        name: 'Detail',
        details: '3 illustrations + Source',
        price: 90,
        isPopular: true,
      ),
      ServicePackage(
        name: 'Series',
        details: '8 illustrations + License',
        price: 200,
      ),
    ],
    characterName: 'Blaze',
    characterColor: Color(0xFF4DA3FF),
    characterImage: 'assets/characters/blaze.jpg',
  ),
  ServiceModel(
    id: 'social-media-design',
    title: 'Social Media Design',
    icon: AppIcons.socialMedia,
    accentColor: Color(0xFFF0883A),
    rating: 4.9,
    reviewCount: 312,
    description:
        'Make your social media pop with consistent, on-brand visuals that drive engagement.',
    tags: ['Instagram', 'Facebook', 'LinkedIn', 'Twitter'],
    deliveryTime: '1-2 days',
    packages: [
      ServicePackage(
        name: 'Starter',
        details: '5 posts · 1 platform',
        price: 20,
      ),
      ServicePackage(
        name: 'Growth',
        details: '15 posts · 3 platforms',
        price: 60,
        isPopular: true,
      ),
      ServicePackage(
        name: 'Pro',
        details: '30 posts + Stories + Reels covers',
        price: 120,
      ),
    ],
    characterName: 'Knox',
    characterColor: Color(0xFFFF8A2B),
    characterImage: 'assets/characters/knox.jpg',
  ),
  ServiceModel(
    id: 'advertising-marketing',
    title: 'Advertising & Marketing',
    icon: AppIcons.advertising,
    accentColor: Color(0xFFF07030),
    rating: 4.8,
    reviewCount: 138,
    description:
        'High-converting ad creatives and marketing materials that drive results.',
    tags: ['Google Ads', 'Facebook Ads', 'Banners', 'Display'],
    deliveryTime: '2-3 days',
    packages: [
      ServicePackage(name: 'Basic', details: '3 ad creatives', price: 30),
      ServicePackage(
        name: 'Campaign',
        details: '10 creatives · Multiple sizes',
        price: 80,
        isPopular: true,
      ),
      ServicePackage(name: 'Full', details: 'Complete ad campaign', price: 180),
    ],
    characterName: 'Nova',
    characterColor: Color(0xFFFF6A2B),
    characterImage: 'assets/characters/nova.jpg',
  ),
  ServiceModel(
    id: 'ecommerce-design',
    title: 'Ecommerce Design',
    icon: AppIcons.ecommerce,
    accentColor: Color(0xFF4CAF50),
    rating: 4.9,
    reviewCount: 52,
    description:
        'Product pages and store designs that maximize conversions and sales.',
    tags: ['Shopify', 'WooCommerce', 'Amazon', 'Product'],
    deliveryTime: '4-7 days',
    packages: [
      ServicePackage(name: 'Product', details: '5 product images', price: 50),
      ServicePackage(
        name: 'Store',
        details: 'Full store design',
        price: 150,
        isPopular: true,
      ),
      ServicePackage(name: 'Brand', details: 'Store + Brand kit', price: 300),
    ],
    characterName: 'Zora',
    characterColor: Color(0xFF35E07A),
    characterImage: 'assets/characters/zora.jpg',
  ),
  ServiceModel(
    id: 'email-newsletter',
    title: 'Email & Newsletter',
    icon: AppIcons.newsletter,
    accentColor: Color(0xFF3B82F6),
    rating: 4.9,
    reviewCount: 183,
    description: 'Engaging email templates that get opened, read, and clicked.',
    tags: ['Mailchimp', 'HTML', 'Newsletter', 'Campaign'],
    deliveryTime: '1-2 days',
    packages: [
      ServicePackage(name: 'Single', details: '1 template · HTML', price: 25),
      ServicePackage(
        name: 'Series',
        details: '4 templates · Mobile',
        price: 70,
        isPopular: true,
      ),
      ServicePackage(
        name: 'Campaign',
        details: '8 templates + Strategy',
        price: 150,
      ),
    ],
    characterName: 'Jacks',
    characterColor: Color(0xFF3D8BFF),
    characterImage: 'assets/characters/jacks.jpg',
  ),
  ServiceModel(
    id: 'fashion-apparel',
    title: 'Fashion & Apparel',
    icon: AppIcons.fashion,
    accentColor: Color(0xFFE0A526),
    rating: 0,
    reviewCount: 0,
    description:
        'Fashion and apparel design, from clothing graphics to full collections.',
    tags: ['Apparel', 'Clothing', 'Prints', 'Lookbooks'],
    deliveryTime: 'To be confirmed',
    // Packages and prices are not decided yet. There is no Figma screen for
    // this service, so its Service screen shows "coming soon" for now.
    packages: [],
    characterName: 'Goldie',
    characterColor: Color(0xFFFFC21A),
    characterImage: 'assets/characters/goldie.jpg',
  ),
];
