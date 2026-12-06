import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../data/repositories/auth_repository.dart';
import '../data/repositories/dictionary_repository.dart';
import '../data/repositories/lesson_repository.dart';
import '../data/repositories/user_repository.dart';
import '../data/services/api_client.dart';
import '../data/services/database_service.dart';
import '../data/services/local_storage_service.dart';
import '../data/services/study_session_tracker.dart';
import '../data/services/supabase_service.dart';
import '../data/services/tts_service.dart';
import '../ui/features/auth/view_models/auth_view_model.dart';
import '../ui/features/dictionary/view_models/dictionary_view_model.dart';
import '../ui/features/dictionary/view_models/sign_detail_view_model.dart';
import '../ui/features/lessons/view_models/lesson_detail_view_model.dart';
import '../ui/features/lessons/view_models/lesson_list_view_model.dart';
import '../ui/features/onboarding/view_models/onboarding_view_model.dart';

/// Registrasi Dependency Injection (DI) berlapis:
/// 1. Services (stateless API / Storage / Supabase)
/// 2. Repositories (single source of truth)
/// 3. ViewModels (ChangeNotifier)
class AppInjection extends StatelessWidget {
  final Widget child;
  final LocalStorageService localStorageService;
  final ApiClient apiClient;
  final SupabaseService? supabaseService;
  final DatabaseService? databaseService;
  final UserRepository? userRepository;

  const AppInjection({
    super.key,
    required this.child,
    required this.localStorageService,
    required this.apiClient,
    this.supabaseService,
    this.databaseService,
    this.userRepository,
  });

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        // --- 1. Services ---
        Provider<LocalStorageService>.value(value: localStorageService),
        Provider<ApiClient>.value(value: apiClient),
        Provider<TtsService>(create: (_) => TtsService()),
        if (databaseService != null)
          Provider<DatabaseService>.value(value: databaseService!),
        if (supabaseService != null)
          Provider<SupabaseService>.value(value: supabaseService!),
        if (userRepository != null)
          Provider<UserRepository>.value(value: userRepository!),

        // --- 2. Repositories ---
        ProxyProvider3<LocalStorageService, ApiClient, SupabaseService?, AuthRepository>(
          update: (_, storage, client, supabase, _) => AuthRepository(
            storage: storage,
            apiClient: client,
            supabaseService: supabase,
            userRepository: userRepository,
          ),
        ),
        ProxyProvider3<LocalStorageService, ApiClient, SupabaseService?, LessonRepository>(
          update: (_, storage, client, supabase, _) => LessonRepository(
            storage: storage,
            apiClient: client,
            supabaseService: supabase,
            databaseService: databaseService,
          ),
        ),
        ProxyProvider3<LocalStorageService, ApiClient, SupabaseService?, DictionaryRepository>(
          update: (_, storage, client, supabase, _) => DictionaryRepository(
            storage: storage,
            apiClient: client,
            supabaseService: supabase,
            databaseService: databaseService,
          ),
        ),
        // Penghitung waktu belajar: jalan selama aplikasi dipakai, mulai
        // saat pengguna masuk (MainShellView). Butuh UserRepository,
        // SupabaseService (untuk id pengguna), dan LocalStorageService.
        ProxyProvider3<UserRepository, SupabaseService?, LocalStorageService, StudySessionTracker>(
          update: (_, userRepo, supabase, storage, previous) =>
              previous ??
              StudySessionTracker(
                userRepository: userRepo,
                supabaseService: supabase,
                storage: storage,
              ),
        ),

        // --- 3. ViewModels ---
        ChangeNotifierProxyProvider<AuthRepository, OnboardingViewModel>(
          create: (ctx) => OnboardingViewModel(
            authRepository: ctx.read<AuthRepository>(),
          ),
          update: (_, repo, vm) => vm ?? OnboardingViewModel(authRepository: repo),
        ),
        ChangeNotifierProxyProvider<AuthRepository, AuthViewModel>(
          create: (ctx) => AuthViewModel(
            authRepository: ctx.read<AuthRepository>(),
          ),
          update: (_, repo, vm) => vm ?? AuthViewModel(authRepository: repo),
        ),
        ChangeNotifierProxyProvider<LessonRepository, LessonListViewModel>(
          create: (ctx) => LessonListViewModel(
            lessonRepository: ctx.read<LessonRepository>(),
            userRepository: ctx.read<UserRepository>(),
          ),
          update: (ctx, repo, vm) =>
              vm ??
              LessonListViewModel(
                lessonRepository: repo,
                userRepository: ctx.read<UserRepository>(),
              ),
        ),
        ChangeNotifierProxyProvider<LessonRepository, LessonDetailViewModel>(
          create: (ctx) => LessonDetailViewModel(
            lessonRepository: ctx.read<LessonRepository>(),
          ),
          update: (_, repo, vm) => vm ?? LessonDetailViewModel(lessonRepository: repo),
        ),
        ChangeNotifierProxyProvider<DictionaryRepository, DictionaryViewModel>(
          create: (ctx) => DictionaryViewModel(
            dictionaryRepository: ctx.read<DictionaryRepository>(),
          ),
          update: (_, repo, vm) => vm ?? DictionaryViewModel(dictionaryRepository: repo),
        ),
        ChangeNotifierProxyProvider<DictionaryRepository, SignDetailViewModel>(
          create: (ctx) => SignDetailViewModel(
            dictionaryRepository: ctx.read<DictionaryRepository>(),
          ),
          update: (_, repo, vm) => vm ?? SignDetailViewModel(dictionaryRepository: repo),
        ),
      ],
      child: child,
    );
  }
}
