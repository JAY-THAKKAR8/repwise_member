import 'package:equatable/equatable.dart';
import '../../../core/api_error.dart';
import '../../../core/safe_cubit.dart';
import 'wallet_repository.dart';

class WalletState extends Equatable {
  final Map<String, dynamic> balance;
  final List<dynamic> transactions;
  final int transactionsTotal;
  final int transactionsPage;
  final bool loadingMoreTransactions;
  final List<dynamic> messages;
  final int messagesTotal;
  final int messagesPage;
  final bool loadingMoreMessages;
  final List<dynamic> packages;
  final bool loading;
  final bool firstLoad;
  final bool recharging;
  final String? error;
  final String? snackbarError;

  const WalletState({
    this.balance = const {},
    this.transactions = const [],
    this.transactionsTotal = 0,
    this.transactionsPage = 1,
    this.loadingMoreTransactions = false,
    this.messages = const [],
    this.messagesTotal = 0,
    this.messagesPage = 1,
    this.loadingMoreMessages = false,
    this.packages = const [],
    this.loading = true,
    this.firstLoad = true,
    this.recharging = false,
    this.error,
    this.snackbarError,
  });

  bool get hasMoreTransactions => transactions.length < transactionsTotal;
  bool get hasMoreMessages => messages.length < messagesTotal;

  WalletState copyWith({
    Map<String, dynamic>? balance,
    List<dynamic>? transactions,
    int? transactionsTotal,
    int? transactionsPage,
    bool? loadingMoreTransactions,
    List<dynamic>? messages,
    int? messagesTotal,
    int? messagesPage,
    bool? loadingMoreMessages,
    List<dynamic>? packages,
    bool? loading,
    bool? firstLoad,
    bool? recharging,
    String? error,
    bool clearError = false,
    String? snackbarError,
    bool clearSnackbarError = false,
  }) {
    return WalletState(
      balance: balance ?? this.balance,
      transactions: transactions ?? this.transactions,
      transactionsTotal: transactionsTotal ?? this.transactionsTotal,
      transactionsPage: transactionsPage ?? this.transactionsPage,
      loadingMoreTransactions: loadingMoreTransactions ?? this.loadingMoreTransactions,
      messages: messages ?? this.messages,
      messagesTotal: messagesTotal ?? this.messagesTotal,
      messagesPage: messagesPage ?? this.messagesPage,
      loadingMoreMessages: loadingMoreMessages ?? this.loadingMoreMessages,
      packages: packages ?? this.packages,
      loading: loading ?? this.loading,
      firstLoad: firstLoad ?? this.firstLoad,
      recharging: recharging ?? this.recharging,
      error: clearError ? null : (error ?? this.error),
      snackbarError: clearSnackbarError ? null : (snackbarError ?? this.snackbarError),
    );
  }

  @override
  List<Object?> get props => [
        balance,
        transactions,
        transactionsTotal,
        transactionsPage,
        loadingMoreTransactions,
        messages,
        messagesTotal,
        messagesPage,
        loadingMoreMessages,
        packages,
        loading,
        firstLoad,
        recharging,
        error,
        snackbarError,
      ];
}

class WalletCubit extends SafeCubit<WalletState> {
  final WalletRepository _repo;
  WalletCubit(this._repo) : super(const WalletState());

  Future<void> load() async {
    emit(state.copyWith(loading: true, clearError: true));
    try {
      final balance = await _repo.fetchBalance();
      final txns = await _repo.fetchTransactions(page: 1);
      final msgs = await _repo.fetchMessages(page: 1);
      final packages = await _repo.fetchPackages();
      emit(state.copyWith(
        balance: balance,
        transactions: txns.items,
        transactionsTotal: txns.total,
        transactionsPage: 1,
        messages: msgs.items,
        messagesTotal: msgs.total,
        messagesPage: 1,
        packages: packages,
        loading: false,
        firstLoad: false,
      ));
    } on ApiError catch (e) {
      if (state.firstLoad) {
        emit(state.copyWith(error: e.message, loading: false, firstLoad: false));
      } else {
        emit(state.copyWith(snackbarError: e.message, loading: false, firstLoad: false));
      }
    }
  }

  Future<void> loadMoreTransactions() async {
    if (state.loadingMoreTransactions || state.loading || !state.hasMoreTransactions) return;
    emit(state.copyWith(loadingMoreTransactions: true));
    try {
      final nextPage = state.transactionsPage + 1;
      final r = await _repo.fetchTransactions(page: nextPage);
      emit(state.copyWith(transactions: [...state.transactions, ...r.items], transactionsPage: nextPage, loadingMoreTransactions: false));
    } on ApiError catch (_) {
      emit(state.copyWith(loadingMoreTransactions: false));
    }
  }

  Future<void> loadMoreMessages() async {
    if (state.loadingMoreMessages || state.loading || !state.hasMoreMessages) return;
    emit(state.copyWith(loadingMoreMessages: true));
    try {
      final nextPage = state.messagesPage + 1;
      final r = await _repo.fetchMessages(page: nextPage);
      emit(state.copyWith(messages: [...state.messages, ...r.items], messagesPage: nextPage, loadingMoreMessages: false));
    } on ApiError catch (_) {
      emit(state.copyWith(loadingMoreMessages: false));
    }
  }

  Future<String?> recharge(String packageId) async {
    emit(state.copyWith(recharging: true));
    try {
      final url = await _repo.recharge(packageId);
      return url;
    } on ApiError catch (e) {
      emit(state.copyWith(snackbarError: e.message));
      return null;
    } finally {
      if (!isClosed) emit(state.copyWith(recharging: false));
    }
  }

  void clearSnackbarError() => emit(state.copyWith(clearSnackbarError: true));
}
