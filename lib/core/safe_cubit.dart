import 'package:flutter_bloc/flutter_bloc.dart';

/// Every screen's Cubit awaits a repository call before emitting the result.
/// If the user navigates away (screen disposed -> BlocProvider closes the
/// Cubit) while that await is still in flight, the bare `Cubit.emit` throws
/// `StateError: Cannot emit new states after calling close` once the await
/// resolves — a real, frequent-at-scale crash-report source, not a hypothetical.
/// Every Cubit in this app should extend this instead of `Cubit` directly.
abstract class SafeCubit<State> extends Cubit<State> {
  SafeCubit(super.initialState);

  @override
  void emit(State state) {
    if (isClosed) return;
    super.emit(state);
  }
}
