import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:intl/intl.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../../domain/entities/app_user.dart';
import '../../domain/entities/order.dart';

class PdfInvoiceService {
  Future<File> generateOrderInvoice({
    required Order order,
    required AppUser user,
  }) async {
    final dir = await getTemporaryDirectory();
    final fileName = 'Factura_${order.id.replaceAll(RegExp(r"[^A-Za-z0-9_-]"), "_")}.pdf';
    final file = File(p.join(dir.path, fileName));

    final lines = <String>[
      'HTMLSTORE ECUADOR - COMPROBANTE ELECTRONICO',
      '------------------------------------------------------------',
      'Factura / Pedido : ${order.id}',
      'Fecha emision    : ${DateFormat("dd/MM/yyyy HH:mm").format(order.createdAt)}',
      'Estado actual    : ${order.status}',
      'Modalidad        : ${order.deliveryMode}',
      '------------------------------------------------------------',
      'DATOS DEL CLIENTE',
      'Nombre    : ${_ascii(user.name)}',
      'Correo    : ${_ascii(user.email)}',
      'Telefono  : ${_ascii(user.phone.isEmpty ? "N/A" : user.phone)}',
      'Direccion : ${_ascii(user.address.isEmpty ? "Retiro en tienda" : user.address)}',
      '------------------------------------------------------------',
      'DETALLE DE ARTICULOS',
    ];

    for (final item in order.items) {
      final lineTotal = item.unitPrice * item.quantity;
      final itemName = _ascii(item.productName);
      final trimmedName = itemName.length > 28 ? '${itemName.substring(0, 25)}...' : itemName;
      lines.add(
        '${item.quantity}x ${trimmedName.padRight(29)} \$${lineTotal.toStringAsFixed(2)}',
      );
    }

    lines.addAll([
      '------------------------------------------------------------',
      'Subtotal       : \$${order.subtotal.toStringAsFixed(2)} USD',
      'IVA (15%)      : \$${order.iva.toStringAsFixed(2)} USD',
      'TOTAL PAGADO   : \$${order.total.toStringAsFixed(2)} USD',
      '------------------------------------------------------------',
      'Gracias por tu compra en HTMLStore - ESPE Desarrollo Movil',
    ]);

    final pdfBytes = _buildMinimalPdf(lines);
    await file.writeAsBytes(pdfBytes, flush: true);
    if (!await file.exists() || await file.length() <= 0) {
      throw Exception('No se pudo generar el comprobante PDF.');
    }
    return file;
  }

  static String _ascii(String input) {
    const replacements = {
      'á': 'a',
      'é': 'e',
      'í': 'i',
      'ó': 'o',
      'ú': 'u',
      'Á': 'A',
      'É': 'E',
      'Í': 'I',
      'Ó': 'O',
      'Ú': 'U',
      'ñ': 'n',
      'Ñ': 'N',
    };
    var out = input;
    replacements.forEach((k, v) => out = out.replaceAll(k, v));
    return out.replaceAll(RegExp(r'[^\x20-\x7E]'), '');
  }

  static String _escapePdfText(String s) =>
      s.replaceAll(r'\', r'\\').replaceAll('(', r'\(').replaceAll(')', r'\)');

  static List<int> _buildMinimalPdf(List<String> lines) {
    final streamBuf = StringBuffer()
      ..writeln('BT')
      ..writeln('/F1 11 Tf')
      ..writeln('48 770 Td')
      ..writeln('16 TL');

    for (var i = 0; i < lines.length; i++) {
      final escaped = _escapePdfText(lines[i]);
      if (i == 0) {
        streamBuf.writeln('($escaped) Tj');
      } else {
        streamBuf.writeln('T* ($escaped) Tj');
      }
    }
    streamBuf.writeln('ET');

    final streamStr = streamBuf.toString();
    final streamLen = utf8.encode(streamStr).length;

    final objects = <String>[
      '1 0 obj\n<< /Type /Catalog /Pages 2 0 R >>\nendobj\n',
      '2 0 obj\n<< /Type /Pages /Kids [3 0 R] /Count 1 >>\nendobj\n',
      '3 0 obj\n<< /Type /Page /Parent 2 0 R /MediaBox [0 0 612 792] /Contents 4 0 R /Resources << /Font << /F1 5 0 R >> >> >>\nendobj\n',
      '4 0 obj\n<< /Length $streamLen >>\nstream\n$streamStr\nendstream\nendobj\n',
      '5 0 obj\n<< /Type /Font /Subtype /Type1 /BaseFont /Courier >>\nendobj\n',
    ];

    final out = BytesBuilder();
    void writeStr(String s) => out.add(utf8.encode(s));

    writeStr('%PDF-1.4\n');
    final offsets = <int>[0];
    for (final obj in objects) {
      offsets.add(out.length);
      writeStr(obj);
    }

    final xrefOffset = out.length;
    writeStr('xref\n');
    writeStr('0 ${objects.length + 1}\n');
    writeStr('0000000000 65535 f \n');
    for (var i = 1; i < offsets.length; i++) {
      writeStr('${offsets[i].toString().padLeft(10, '0')} 00000 n \n');
    }
    writeStr('trailer\n');
    writeStr('<< /Size ${objects.length + 1} /Root 1 0 R >>\n');
    writeStr('startxref\n');
    writeStr('$xrefOffset\n');
    writeStr('%%EOF\n');

    return out.takeBytes();
  }
}
