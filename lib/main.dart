import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'core/services/hardware_bridge_service.dart';
import 'core/services/local_db_service.dart';
import 'core/services/notification_service.dart';
import 'core/services/pdf_invoice_service.dart';
import 'data/datasources/rest_api_datasource.dart';
import 'data/repositories/auth_repository_impl.dart';
import 'data/repositories/catalog_repository_impl.dart';
import 'data/repositories/order_repository_impl.dart';
import 'domain/usecases/place_order_usecase.dart';
import 'domain/usecases/update_order_status_usecase.dart';
import 'presentation/theme/app_theme.dart';
import 'presentation/viewmodels/auth_viewmodel.dart';
import 'presentation/viewmodels/catalog_viewmodel.dart';
import 'presentation/viewmodels/order_viewmodel.dart';
import 'presentation/views/splash_view.dart';
import 'routes/app_routes.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  final dbService = LocalDbService();
  final hardwareService = HardwareBridgeService();
  final notificationService = NotificationService();
  final pdfInvoiceService = PdfInvoiceService();
  final restApi = RestApiDatasource();

  await notificationService.initialize();

  final authRepository = AuthRepositoryImpl(dbService: dbService);
  final catalogRepository = CatalogRepositoryImpl(dbService: dbService);
  final orderRepository = OrderRepositoryImpl(
    dbService: dbService,
    restApi: restApi,
    notificationService: notificationService,
  );

  runApp(
    HtmlStoreApp(
      hardwareService: hardwareService,
      authViewModel: AuthViewModel(
        authRepository: authRepository,
        hardwareService: hardwareService,
      ),
      catalogViewModel: CatalogViewModel(
        catalogRepository: catalogRepository,
        hardwareService: hardwareService,
      ),
      orderViewModel: OrderViewModel(
        orderRepository: orderRepository,
        placeOrderUseCase: PlaceOrderUseCase(
          orderRepository: orderRepository,
          catalogRepository: catalogRepository,
        ),
        updateOrderStatusUseCase: UpdateOrderStatusUseCase(
          orderRepository: orderRepository,
        ),
        restApi: restApi,
        hardwareService: hardwareService,
        pdfInvoiceService: pdfInvoiceService,
      ),
    ),
  );
}

class HtmlStoreApp extends StatelessWidget {
  const HtmlStoreApp({
    super.key,
    required this.hardwareService,
    required this.authViewModel,
    required this.catalogViewModel,
    required this.orderViewModel,
  });

  final HardwareBridgeService hardwareService;
  final AuthViewModel authViewModel;
  final CatalogViewModel catalogViewModel;
  final OrderViewModel orderViewModel;

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        Provider<HardwareBridgeService>.value(value: hardwareService),
        ChangeNotifierProvider<AuthViewModel>.value(value: authViewModel),
        ChangeNotifierProvider<CatalogViewModel>.value(value: catalogViewModel),
        ChangeNotifierProvider<OrderViewModel>.value(value: orderViewModel),
      ],
      child: MaterialApp(
        title: 'HTMLStore',
        debugShowCheckedModeBanner: false,
        theme: AppTheme.darkTheme,
        initialRoute: SplashView.routeName,
        onGenerateRoute: AppRoutes.onGenerateRoute,
      ),
    );
  }
}
