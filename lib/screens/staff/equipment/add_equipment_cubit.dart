import 'dart:convert';
import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../core/api_error.dart';
import 'add_equipment_repository.dart';

const addEquipmentConditions = {'good': 'Good', 'fair': 'Needs service', 'needs_attention': 'Broken'};

class AddEquipmentState extends Equatable {
  final String category;
  final String condition;
  final DateTime? purchaseDate;
  final DateTime? warrantyEnd;
  final List<String> photos;
  final String? error;
  final bool saving;
  final bool done;

  const AddEquipmentState({this.category = '', this.condition = 'good', this.purchaseDate, this.warrantyEnd, this.photos = const [], this.error, this.saving = false, this.done = false});

  AddEquipmentState copyWith({
    String? category,
    String? condition,
    DateTime? purchaseDate,
    DateTime? warrantyEnd,
    List<String>? photos,
    String? error,
    bool clearError = false,
    bool? saving,
    bool? done,
  }) {
    return AddEquipmentState(
      category: category ?? this.category,
      condition: condition ?? this.condition,
      purchaseDate: purchaseDate ?? this.purchaseDate,
      warrantyEnd: warrantyEnd ?? this.warrantyEnd,
      photos: photos ?? this.photos,
      error: clearError ? null : (error ?? this.error),
      saving: saving ?? this.saving,
      done: done ?? this.done,
    );
  }

  @override
  List<Object?> get props => [category, condition, purchaseDate, warrantyEnd, photos, error, saving, done];
}

class AddEquipmentCubit extends Cubit<AddEquipmentState> {
  final AddEquipmentRepository _repo;
  AddEquipmentCubit(this._repo, {required String initialCategory}) : super(AddEquipmentState(category: initialCategory));

  void setCategory(String v) => emit(state.copyWith(category: v));
  void setCondition(String v) => emit(state.copyWith(condition: v));
  void setPurchaseDate(DateTime v) => emit(state.copyWith(purchaseDate: v));
  void setWarrantyEnd(DateTime v) => emit(state.copyWith(warrantyEnd: v));

  Future<void> addPhoto() async {
    if (state.photos.length >= 6) return;
    final bytes = await _repo.pickPhoto();
    if (bytes == null) return;
    emit(state.copyWith(photos: [...state.photos, 'data:image/jpeg;base64,${base64Encode(bytes)}']));
  }

  void removePhoto(String photo) => emit(state.copyWith(photos: state.photos.where((p) => p != photo).toList()));

  Future<void> save({
    required String name,
    required String assetTag,
    required String brand,
    required String model,
    required String vendor,
    required String location,
    required String serviceDayText,
    required String costText,
  }) async {
    if (name.trim().isEmpty) {
      emit(state.copyWith(error: 'Enter the equipment name'));
      return;
    }
    emit(state.copyWith(saving: true, clearError: true));
    try {
      await _repo.create({
        'name': name.trim(),
        'category': state.category,
        'assetTag': assetTag.trim(),
        'brand': brand.trim(),
        'model': model.trim(),
        'vendor': vendor.trim(),
        'location': location.trim(),
        'serviceDayOfMonth': int.tryParse(serviceDayText) ?? 0,
        'purchaseCost': ((double.tryParse(costText) ?? 0) * 100).round(),
        'purchaseDate': state.purchaseDate != null ? state.purchaseDate!.toIso8601String().substring(0, 10) : '',
        'warrantyEndDate': state.warrantyEnd != null ? state.warrantyEnd!.toIso8601String().substring(0, 10) : '',
        'condition': state.condition,
        'photos': state.photos,
      });
      emit(state.copyWith(saving: false, done: true));
    } on ApiError catch (e) {
      emit(state.copyWith(saving: false, error: e.message));
    }
  }
}
