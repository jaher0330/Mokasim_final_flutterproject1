import 'dart:typed_data';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import '../models/order_model.dart';
import 'format.dart';

/// Units sold and revenue for one product.
class ProductSales {
  final String name;
  final int quantity;
  final double revenue;
  ProductSales({
    required this.name,
    required this.quantity,
    required this.revenue,
  });
}

/// Totals calculated from a list of orders.
class SalesSummary {
  final double totalSales;
  final int orderCount;
  final int itemsSold;
  final double averageOrder;

  /// Best sellers by units sold (up to 5).
  final List<ProductSales> topProducts;

  SalesSummary({
    required this.totalSales,
    required this.orderCount,
    required this.itemsSold,
    required this.averageOrder,
    required this.topProducts,
  });

  factory SalesSummary.from(List<AppOrder> orders) {
    final total = orders.fold(0.0, (acc, o) => acc + o.total);
    final items = orders.fold(0, (acc, o) => acc + o.itemCount);

    final byName = <String, ProductSales>{};
    for (final order in orders) {
      for (final item in order.items) {
        final current = byName[item.name];
        byName[item.name] = ProductSales(
          name: item.name,
          quantity: (current?.quantity ?? 0) + item.quantity,
          revenue: (current?.revenue ?? 0) + item.total,
        );
      }
    }
    final top = byName.values.toList()
      ..sort((a, b) => b.quantity.compareTo(a.quantity));

    return SalesSummary(
      totalSales: total,
      orderCount: orders.length,
      itemsSold: items,
      averageOrder: orders.isEmpty ? 0 : total / orders.length,
      topProducts: top.take(5).toList(),
    );
  }
}

/// The default PDF font has no peso sign, so amounts are written as "PHP 1,248".
String _php(double value) => peso(value).replaceFirst('\u20B1', 'PHP ');

/// Builds the sales report as a PDF document.
Future<Uint8List> buildSalesReportPdf({
  required DateTime start,
  required DateTime end,
  required bool deliveredOnly,
  required List<AppOrder> orders,
}) async {
  final summary = SalesSummary.from(orders);
  final doc = pw.Document();

  pw.Widget cell(String text, {bool bold = false}) => pw.Padding(
        padding: const pw.EdgeInsets.symmetric(horizontal: 6, vertical: 5),
        child: pw.Text(
          text,
          style: pw.TextStyle(
            fontSize: 10,
            fontWeight: bold ? pw.FontWeight.bold : pw.FontWeight.normal,
          ),
        ),
      );

  pw.Widget table(
    List<String> headers,
    List<List<String>> rows, {
    Map<int, pw.TableColumnWidth>? widths,
  }) =>
      pw.Table(
        border: pw.TableBorder.all(color: PdfColors.grey400, width: 0.5),
        columnWidths: widths,
        children: [
          pw.TableRow(
            decoration: const pw.BoxDecoration(color: PdfColors.grey200),
            children: headers.map((h) => cell(h, bold: true)).toList(),
          ),
          for (final r in rows)
            pw.TableRow(children: r.map((c) => cell(c)).toList()),
        ],
      );

  pw.Widget heading(String text) => pw.Padding(
        padding: const pw.EdgeInsets.only(top: 18, bottom: 6),
        child: pw.Text(
          text,
          style: pw.TextStyle(fontSize: 13, fontWeight: pw.FontWeight.bold),
        ),
      );

  doc.addPage(
    pw.MultiPage(
      pageFormat: PdfPageFormat.a4,
      margin: const pw.EdgeInsets.all(32),
      build: (context) => [
        pw.Text(
          'StyleNest Clothing',
          style: pw.TextStyle(fontSize: 22, fontWeight: pw.FontWeight.bold),
        ),
        pw.Text('Sales Report', style: pw.TextStyle(fontSize: 14)),
        pw.SizedBox(height: 10),
        pw.Text('Period: ${shortDate(start)} to ${shortDate(end)}'),
        pw.Text('Orders included: ${deliveredOnly ? 'Delivered only' : 'All orders'}'),
        pw.Text('Generated on: ${shortDate(DateTime.now())}'),
        heading('Summary'),
        table(
          ['Measure', 'Value'],
          [
            ['Total sales', _php(summary.totalSales)],
            ['Number of orders', '${summary.orderCount}'],
            ['Items sold', '${summary.itemsSold}'],
            ['Average order value', _php(summary.averageOrder)],
          ],
        ),
        if (summary.topProducts.isNotEmpty) ...[
          heading('Top selling products'),
          table(
            ['Product', 'Units sold', 'Sales'],
            [
              for (final p in summary.topProducts)
                [p.name, '${p.quantity}', _php(p.revenue)],
            ],
          ),
        ],
        heading('Orders'),
        if (orders.isEmpty)
          pw.Text('No orders in this period.')
        else
          table(
            ['Order', 'Date', 'Customer', 'Status', 'Total'],
            [
              for (final o in orders)
                [
                  o.orderNumber,
                  shortDate(o.createdAt),
                  o.fullName,
                  o.status,
                  _php(o.total),
                ],
            ],
            widths: {
              0: pw.FlexColumnWidth(2),
              1: pw.FlexColumnWidth(2),
              2: pw.FlexColumnWidth(3),
              3: pw.FlexColumnWidth(2),
              4: pw.FlexColumnWidth(2),
            },
          ),
      ],
    ),
  );

  return doc.save();
}