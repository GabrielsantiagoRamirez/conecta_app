import 'package:bloc_concurrency/bloc_concurrency.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../data/product_categories_repository.dart';
import '../../domain/entities/product_category.dart';

sealed class ProductSubcategoryEvent {
  const ProductSubcategoryEvent();
}

final class ProductSubcategoryLoad extends ProductSubcategoryEvent {
  const ProductSubcategoryLoad(this.businessCategoryId);
  final int businessCategoryId;
}

class ProductSubcategoryState {
  const ProductSubcategoryState({
    this.loading = true,
    this.categories = const [],
    this.businessCategoryId,
  });

  final bool loading;
  final List<ProductCategory> categories;
  final int? businessCategoryId;

  ProductSubcategoryState copyWith({
    bool? loading,
    List<ProductCategory>? categories,
    int? businessCategoryId,
  }) => ProductSubcategoryState(
    loading: loading ?? this.loading,
    categories: categories ?? this.categories,
    businessCategoryId: businessCategoryId ?? this.businessCategoryId,
  );
}

class ProductSubcategoryBloc
    extends Bloc<ProductSubcategoryEvent, ProductSubcategoryState> {
  ProductSubcategoryBloc(this._repository)
    : super(const ProductSubcategoryState()) {
    on<ProductSubcategoryLoad>(_onLoad, transformer: restartable());
  }

  final ProductCategoriesRepository _repository;

  Future<void> _onLoad(
    ProductSubcategoryLoad event,
    Emitter<ProductSubcategoryState> emit,
  ) async {
    emit(
      state.copyWith(
        loading: true,
        categories: const [],
        businessCategoryId: event.businessCategoryId,
      ),
    );
    final result = await _repository.byBusinessCategory(
      event.businessCategoryId,
    );
    if (isClosed || emit.isDone) return;
    result.when(
      success: (categories) => emit(
        state.copyWith(
          loading: false,
          categories: categories,
          businessCategoryId: event.businessCategoryId,
        ),
      ),
      failure: (_) => emit(
        state.copyWith(
          loading: false,
          categories: const [],
          businessCategoryId: event.businessCategoryId,
        ),
      ),
    );
  }
}
