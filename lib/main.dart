import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'core/services/biometric_service.dart';
import 'core/services/fcm_service.dart';
import 'core/services/hardware_bridge_service.dart';
import 'core/services/local_db_service.dart';
import 'core/services/location_service.dart';
import 'core/services/notification_service.dart';
import 'core/services/pdf_invoice_service.dart';
import 'core/theme/app_theme.dart';
import 'data/datasources/rest_api_datasource.dart';
import 'data/repositories/auth_repository_impl.dart';
import 'data/repositories/catalog_repository_impl.dart';
import 'data/repositories/order_repository_impl.dart';
import 'domain/usecases/place_order_usecase.dart';
import 'domain/usecases/update_order_status_usecase.dart';
import 'presentation/viewmodels/auth_viewmodel.dart';
import 'presentation/viewmodels/cart_viewmodel.dart';
import 'presentation/viewmodels/notification_viewmodel.dart';
import 'presentation/viewmodels/order_viewmodel.dart';
import 'presentation/viewmodels/store_viewmodel.dart';
import 'presentation/viewmodels/theme_viewmodel.dart';
import 'presentation/views/splash/splash_view.dart';
import 'routes/app_routes.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp();
  FirebaseMessaging.onBackgroundMessage(firebaseMessagingBackgroundHandler);

  final dbService = LocalDbService();
  final hardwareService = HardwareBridgeService();
  final biometricService = BiometricService();
  final locationService = LocationService();
  final notificationService = NotificationService();
  final fcmService = FcmService(notificationService: notificationService);
  final pdfInvoiceService = PdfInvoiceService();
  final restApi = RestApiDatasource();

  await fcmService.initialize();

  final authRepository = AuthRepositoryImpl(dbService: dbService);
  final catalogRepository = CatalogRepositoryImpl(dbService: dbService);
  final orderRepository = OrderRepositoryImpl(
    dbService: dbService,
    restApi: restApi,
    fcmService: fcmService,
  );

  final themeViewModel = ThemeViewModel();
  await themeViewModel.loadThemeMode();

  runApp(
    HtmlStoreApp(
      fcmService: fcmService,
      hardwareService: hardwareService,
      themeViewModel: themeViewModel,
      authViewModel: AuthViewModel(
        authRepository: authRepository,
        hardwareService: hardwareService,
        biometricService: biometricService,
        locationService: locationService,
        fcmService: fcmService,
      ),
      storeViewModel: StoreViewModel(catalogRepository: catalogRepository),
      cartViewModel: CartViewModel(catalogRepository: catalogRepository),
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
      notificationViewModel: NotificationViewModel(
        orderRepository: orderRepository,
      ),
    ),
  );
}

class HtmlStoreApp extends StatelessWidget {
  const HtmlStoreApp({
    super.key,
    required this.fcmService,
    required this.hardwareService,
    required this.themeViewModel,
    required this.authViewModel,
    required this.storeViewModel,
    required this.cartViewModel,
    required this.orderViewModel,
    required this.notificationViewModel,
  });

  final FcmService fcmService;
  final HardwareBridgeService hardwareService;
  final ThemeViewModel themeViewModel;
  final AuthViewModel authViewModel;
  final StoreViewModel storeViewModel;
  final CartViewModel cartViewModel;
  final OrderViewModel orderViewModel;
  final NotificationViewModel notificationViewModel;

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        Provider<FcmService>.value(value: fcmService),
        Provider<HardwareBridgeService>.value(value: hardwareService),
        ChangeNotifierProvider<ThemeViewModel>.value(value: themeViewModel),
        ChangeNotifierProvider<AuthViewModel>.value(value: authViewModel),
        ChangeNotifierProvider<StoreViewModel>.value(value: storeViewModel),
        ChangeNotifierProvider<CartViewModel>.value(value: cartViewModel),
        ChangeNotifierProvider<OrderViewModel>.value(value: orderViewModel),
        ChangeNotifierProvider<NotificationViewModel>.value(
          value: notificationViewModel,
        ),
      ],
      child: Consumer<ThemeViewModel>(
        builder: (context, themeVm, _) => MaterialApp(
          title: 'HTMLStore',
          debugShowCheckedModeBanner: false,
          theme: AppTheme.light(),
          darkTheme: AppTheme.dark(),
          themeMode: themeVm.themeMode,
          initialRoute: SplashView.routeName,
          onGenerateRoute: AppRoutes.onGenerateRoute,
        ),
      ),
    );
  }
}
