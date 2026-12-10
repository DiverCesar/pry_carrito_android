import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../../domain/entities/app_user.dart';
import '../../domain/entities/order.dart';

class PdfInvoiceService {
  static const _channel = MethodChannel('com.htmlstore.pry_carrito/hardware');

  Future<File> generateOrderInvoice({
    required Order order,
    required AppUser user,
  }) async {
    final dir = await getTemporaryDirectory();
    final fileName =
        'Factura_${order.id.replaceAll(RegExp(r"[^A-Za-z0-9_-]"), "_")}.pdf';
    final file = File(p.join(dir.path, fileName));
    final createdAtLabel = DateFormat('dd/MM/yyyy HH:mm').format(
      order.createdAt.toLocal(),
    );

    final renderedNative = await _tryNativeBrandedPdf(
      file.path,
      order: order,
      user: user,
      createdAtLabel: createdAtLabel,
    );

    if (!renderedNative) {
      final pdfBytes = buildFallbackBrandedPdfBytes(
        order: order,
        user: user,
        createdAtLabel: createdAtLabel,
      );
      await file.writeAsBytes(pdfBytes, flush: true);
    }

    if (!await file.exists() || await file.length() <= 0) {
      throw Exception('No se pudo generar el comprobante PDF.');
    }
    return file;
  }

  Future<bool> _tryNativeBrandedPdf(
    String outputPath, {
    required Order order,
    required AppUser user,
    required String createdAtLabel,
  }) async {
    try {
      final ok = await _channel.invokeMethod<bool>('generateBrandedInvoicePdf', {
        'outputPath': outputPath,
        'orderId': order.id,
        'createdAtLabel': createdAtLabel,
        'status': order.status,
        'deliveryMode': order.deliveryMode,
        'customerName': user.name,
        'customerEmail': user.email,
        'customerPhone': user.phone.isEmpty ? 'N/A' : user.phone,
        'customerAddress':
            user.address.isEmpty ? 'Retiro en tienda' : user.address,
        'items': order.items.map((e) => e.toJson()).toList(growable: false),
        'subtotal': order.subtotal,
        'iva': order.iva,
        'total': order.total,
      });
      return ok == true;
    } catch (_) {
      return false;
    }
  }

  static String _winAnsiSafe(String input) {
    final codeUnits = <int>[];
    for (final rune in input.runes) {
      if (rune >= 0x20 && rune <= 0xFF) {
        codeUnits.add(rune);
      } else {
        codeUnits.add(0x20);
      }
    }
    return String.fromCharCodes(codeUnits);
  }

  static String _escapePdfText(String s) =>
      _winAnsiSafe(s).replaceAll(r'\', r'\\').replaceAll('(', r'\(').replaceAll(')', r'\)');

  static List<int> buildFallbackBrandedPdfBytes({
    required Order order,
    required AppUser user,
    required String createdAtLabel,
  }) {
    final streamBuf = StringBuffer();

    // Header Vino HTMLStore (#8E1C3A -> 0.557 0.110 0.227)
    streamBuf
      ..writeln('0.557 0.110 0.227 rg')
      ..writeln('36 690 523 74 re f')
      ..writeln('1 1 1 rg')
      ..writeln('BT /F2 20 Tf 52 736 Td (${_escapePdfText("HTMLStore")}) Tj ET')
      ..writeln('BT /F1 10 Tf 52 718 Td (${_escapePdfText("COMPROBANTE ELECTRÓNICO")}) Tj ET')
      ..writeln('BT /F2 11 Tf 395 736 Td (${_escapePdfText(order.id)}) Tj ET')
      ..writeln('BT /F1 9 Tf 395 720 Td (${_escapePdfText("Fecha: $createdAtLabel")}) Tj ET')
      ..writeln('BT /F2 9 Tf 395 704 Td (${_escapePdfText("Estado: ${order.status}")}) Tj ET');

    // Tarjeta Cliente (#F7F7F8)
    streamBuf
      ..writeln('0.969 0.969 0.973 rg')
      ..writeln('36 588 523 86 re f')
      ..writeln('0.902 0.902 0.918 RG 1 w 36 588 523 86 re S')
      ..writeln('0.557 0.110 0.227 rg')
      ..writeln('BT /F2 9.5 Tf 50 656 Td (${_escapePdfText("DATOS DEL CLIENTE Y ENTREGA")}) Tj ET')
      ..writeln('0.067 0.067 0.078 rg')
      ..writeln('BT /F2 10.5 Tf 50 640 Td (${_escapePdfText(user.name)}) Tj ET')
      ..writeln('BT /F1 9.5 Tf 50 624 Td (${_escapePdfText("Correo: ${user.email}  ·  Tel: ${user.phone.isEmpty ? "N/A" : user.phone}")}) Tj ET')
      ..writeln('BT /F1 9.5 Tf 50 609 Td (${_escapePdfText("Modalidad: ${order.deliveryMode}")}) Tj ET')
      ..writeln('BT /F1 9.5 Tf 50 595 Td (${_escapePdfText("Dirección: ${user.address.isEmpty ? "Retiro en tienda" : user.address}")}) Tj ET');

    // Encabezado de tabla
    var y = 550.0;
    streamBuf
      ..writeln('0.961 0.910 0.925 rg')
      ..writeln('36 $y 523 24 re f')
      ..writeln('0.557 0.110 0.227 rg')
      ..writeln('BT /F2 9.5 Tf 48 ${y + 8} Td (${_escapePdfText("CANT.   PRODUCTO")}) Tj ET')
      ..writeln('BT /F2 9.5 Tf 470 ${y + 8} Td (${_escapePdfText("SUBTOTAL")}) Tj ET');

    y -= 22;
    streamBuf.writeln('0.067 0.067 0.078 rg');
    for (final item in order.items) {
      if (y < 150) break;
      final lineTotal = (item.unitPrice * item.quantity).toStringAsFixed(2);
      final name = item.productName.length > 46
          ? '${item.productName.substring(0, 43)}...'
          : item.productName;
      streamBuf
        ..writeln('BT /F1 10 Tf 48 $y Td (${_escapePdfText("${item.quantity}x      $name")}) Tj ET')
        ..writeln('BT /F1 10 Tf 470 $y Td (${_escapePdfText("\$$lineTotal")}) Tj ET');
      y -= 20;
    }

    // Totales
    final boxY = y - 82;
    streamBuf
      ..writeln('0.969 0.969 0.973 rg')
      ..writeln('320 $boxY 239 74 re f')
      ..writeln('0.557 0.110 0.227 RG 1.2 w 320 $boxY 239 74 re S')
      ..writeln('0.067 0.067 0.078 rg')
      ..writeln('BT /F1 10 Tf 334 ${boxY + 52} Td (${_escapePdfText("Subtotal:")}) Tj ET')
      ..writeln('BT /F1 10 Tf 470 ${boxY + 52} Td (${_escapePdfText("\$${order.subtotal.toStringAsFixed(2)}")}) Tj ET')
      ..writeln('BT /F1 10 Tf 334 ${boxY + 34} Td (${_escapePdfText("IVA (15%):")}) Tj ET')
      ..writeln('BT /F1 10 Tf 470 ${boxY + 34} Td (${_escapePdfText("\$${order.iva.toStringAsFixed(2)}")}) Tj ET')
      ..writeln('0.557 0.110 0.227 rg')
      ..writeln('BT /F2 12 Tf 334 ${boxY + 12} Td (${_escapePdfText("TOTAL PAGADO:")}) Tj ET')
      ..writeln('BT /F2 12 Tf 470 ${boxY + 12} Td (${_escapePdfText("\$${order.total.toStringAsFixed(2)}")}) Tj ET');

    // Pie de página
    streamBuf
      ..writeln('0.361 0.361 0.400 rg')
      ..writeln('BT /F1 9 Tf 135 42 Td (${_escapePdfText("Gracias por tu compra en HTMLStore · Comprobante v1.2.2")}) Tj ET');

    final streamBytes = latin1.encode(streamBuf.toString());
    final streamStr = latin1.decode(streamBytes);

    final objects = <String>[
      '1 0 obj\n<< /Type /Catalog /Pages 2 0 R >>\nendobj\n',
      '2 0 obj\n<< /Type /Pages /Kids [3 0 R] /Count 1 >>\nendobj\n',
      '3 0 obj\n<< /Type /Page /Parent 2 0 R /MediaBox [0 0 595 842] /Contents 4 0 R /Resources << /Font << /F1 5 0 R /F2 6 0 R >> >> >>\nendobj\n',
      '4 0 obj\n<< /Length ${streamBytes.length} >>\nstream\n$streamStr\nendstream\nendobj\n',
      '5 0 obj\n<< /Type /Font /Subtype /Type1 /BaseFont /Helvetica /Encoding /WinAnsiEncoding >>\nendobj\n',
      '6 0 obj\n<< /Type /Font /Subtype /Type1 /BaseFont /Helvetica-Bold /Encoding /WinAnsiEncoding >>\nendobj\n',
    ];

    final out = BytesBuilder();
    void writeStr(String s) => out.add(latin1.encode(s));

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

    return out.toBytes();
  }
}
