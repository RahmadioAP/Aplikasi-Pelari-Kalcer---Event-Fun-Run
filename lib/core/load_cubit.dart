import 'package:dio/dio.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

/// State sederhana untuk data yang dimuat (loading / data / error).
class Load<T> {
  final bool loading;
  final T? data;
  final String? error;
  const Load({this.loading = false, this.data, this.error});
}

String errorMessage(Object e) {
  if (e is DioException) {
    final d = e.response?.data;
    if (d is Map && d['message'] is String) return d['message'] as String;
    return 'Tidak bisa terhubung ke server. Periksa koneksi internet kamu.';
  }
  return e.toString().replaceFirst('Exception: ', '');
}

abstract class LoadCubit<T> extends Cubit<Load<T>> {
  LoadCubit([Load<T>? initial]) : super(initial ?? Load<T>(loading: true));

  Future<T> fetch();

  Future<void> load() async {
    emit(Load<T>(loading: true, data: state.data));
    try {
      final d = await fetch();
      if (!isClosed) emit(Load<T>(data: d));
    } catch (e) {
      if (!isClosed) emit(Load<T>(data: state.data, error: errorMessage(e)));
    }
  }
}
