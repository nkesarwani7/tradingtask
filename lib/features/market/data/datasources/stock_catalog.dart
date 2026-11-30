import '../../domain/entities/stock.dart';

/// The ten stocks available in the app. Prices are multiples of 5 paise
/// (₹0.05), the smallest price step on Indian exchanges.
const stockCatalog = <Stock>[
  Stock(symbol: 'RELIANCE', name: 'Reliance Industries', previousClosePaise: 295040),
  Stock(symbol: 'TCS', name: 'Tata Consultancy Services', previousClosePaise: 385575),
  Stock(symbol: 'INFY', name: 'Infosys', previousClosePaise: 155410),
  Stock(symbol: 'HDFCBANK', name: 'HDFC Bank', previousClosePaise: 165230),
  Stock(symbol: 'ICICIBANK', name: 'ICICI Bank', previousClosePaise: 110265),
  Stock(symbol: 'SBIN', name: 'State Bank of India', previousClosePaise: 82045),
  Stock(symbol: 'ITC', name: 'ITC', previousClosePaise: 43115),
  Stock(symbol: 'LT', name: 'Larsen & Toubro', previousClosePaise: 350020),
  Stock(symbol: 'BHARTIARTL', name: 'Bharti Airtel', previousClosePaise: 145290),
  Stock(symbol: 'AXISBANK', name: 'Axis Bank', previousClosePaise: 114560),
];
