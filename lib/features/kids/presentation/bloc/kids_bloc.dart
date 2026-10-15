import 'package:bloc_concurrency/bloc_concurrency.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/errors/user_error_message.dart';
import '../../../../core/result/result.dart';
import '../../domain/repositories/kids_repository.dart';
import 'kids_event.dart';
import 'kids_state.dart';

export 'kids_event.dart';

class KidsBloc extends Bloc<KidsEvent, KidsState> {
  KidsBloc(this._repository) : super(const KidsState()) {
    on<KidsLoadChildren>(_onLoadChildren);
    on<KidsLoadChild>(_onLoadChild);
    on<KidsSaveChild>(_onSaveChild, transformer: droppable());
    on<KidsDeleteChild>(_onDeleteChild, transformer: droppable());
    on<KidsSaveAllowedBusinesses>(
      _onSaveAllowedBusinesses,
      transformer: droppable(),
    );
    on<KidsLoadBusinessCandidates>(
      _onLoadBusinessCandidates,
      transformer: restartable(),
    );
    on<KidsLoadCategoryCandidates>(_onLoadCategoryCandidates);
    on<KidsLoadAllowedCategories>(_onLoadAllowedCategories);
    on<KidsSaveAllowedCategories>(
      _onSaveAllowedCategories,
      transformer: droppable(),
    );
    on<KidsLinkChild>(_onLinkChild, transformer: droppable());
    on<KidsUploadChildPhoto>(_onUploadChildPhoto, transformer: droppable());
    on<KidsCreateKidAccount>(_onCreateKidAccount, transformer: droppable());
    on<KidsUpdateKidPin>(_onUpdateKidPin, transformer: droppable());
  }

  final KidsRepository _repository;

  Future<void> run(KidsEvent event) async {
    add(event);
    await event.completer.future;
  }

  Future<T> runFor<T>(KidsEvent event) async {
    add(event);
    final value = await event.completer.future;
    return value as T;
  }

  Future<void> _onLoadChildren(
    KidsLoadChildren event,
    Emitter<KidsState> emit,
  ) async {
    try {
      await _loadChildren(emit);
    } finally {
      _finish(event, null);
    }
  }

  Future<void> _onLoadChild(
    KidsLoadChild event,
    Emitter<KidsState> emit,
  ) async {
    try {
      await _loadChild(event.childId, emit);
    } finally {
      _finish(event, null);
    }
  }

  Future<void> _onSaveChild(
    KidsSaveChild event,
    Emitter<KidsState> emit,
  ) async {
    Object? errorResult;
    try {
      emit(
        state.copyWith(status: KidsStatus.actionLoading, clearMessages: true),
      );
      final result = event.childId == null
          ? await _repository.createChild(event.data)
          : await _repository.updateChild(event.childId!, event.data);
      if (isClosed || emit.isDone) return;
      switch (result) {
        case Success():
          emit(
            state.copyWith(
              status: KidsStatus.saved,
              successMessage: event.childId == null
                  ? 'Menor creado.'
                  : 'Menor actualizado.',
            ),
          );
          errorResult = null;
        case Failure(:final error):
          emit(
            state.copyWith(
              status: KidsStatus.loaded,
              errorMessage: UserErrorMessage.from(error),
            ),
          );
          errorResult = error;
      }
    } finally {
      _finish(event, errorResult);
    }
  }

  Future<void> _onDeleteChild(
    KidsDeleteChild event,
    Emitter<KidsState> emit,
  ) async {
    try {
      emit(
        state.copyWith(status: KidsStatus.actionLoading, clearMessages: true),
      );
      final result = await _repository.deleteChild(event.childId);
      if (isClosed || emit.isDone) return;
      switch (result) {
        case Success():
          emit(
            state.copyWith(
              status: KidsStatus.loaded,
              successMessage: 'Menor eliminado.',
            ),
          );
          if (isClosed || emit.isDone) return;
          add(KidsLoadChildren());
        case Failure(:final error):
          emit(
            state.copyWith(
              status: KidsStatus.loaded,
              errorMessage: UserErrorMessage.from(error),
            ),
          );
      }
    } finally {
      _finish(event, null);
    }
  }

  Future<void> _onSaveAllowedBusinesses(
    KidsSaveAllowedBusinesses event,
    Emitter<KidsState> emit,
  ) async {
    var ok = false;
    try {
      emit(
        state.copyWith(status: KidsStatus.actionLoading, clearMessages: true),
      );
      final result = await _repository.saveAllowedBusinesses(
        event.childId,
        event.businessIds,
      );
      if (isClosed || emit.isDone) return;
      switch (result) {
        case Success():
          final refreshed = await _repository.allowedBusinesses(event.childId);
          if (isClosed || emit.isDone) return;
          refreshed.when(
            success: (items) => emit(
              state.copyWith(
                status: KidsStatus.loaded,
                successMessage: 'Comercios permitidos actualizados.',
                overview: {...state.overview, 'allowedBusinesses': items},
              ),
            ),
            failure: (_) => emit(
              state.copyWith(
                status: KidsStatus.loaded,
                successMessage: 'Comercios permitidos actualizados.',
              ),
            ),
          );
          ok = true;
        case Failure(:final error):
          emit(
            state.copyWith(
              status: KidsStatus.loaded,
              errorMessage: UserErrorMessage.from(error),
            ),
          );
      }
    } finally {
      _finish(event, ok);
    }
  }

  Future<void> _onLoadBusinessCandidates(
    KidsLoadBusinessCandidates event,
    Emitter<KidsState> emit,
  ) async {
    try {
      emit(state.copyWith(status: KidsStatus.loading, clearMessages: true));
      final result = await _repository.businessCandidates(
        event.childId,
        query: event.query,
        city: event.city,
        categoryId: event.categoryId,
      );
      if (isClosed || emit.isDone) return;
      result.when(
        success: (items) => emit(
          state.copyWith(
            status: KidsStatus.loaded,
            overview: {...state.overview, 'allowedBusinesses': items},
          ),
        ),
        failure: (error) => emit(
          state.copyWith(
            status: KidsStatus.failure,
            errorMessage: UserErrorMessage.from(error),
          ),
        ),
      );
    } finally {
      _finish(event, null);
    }
  }

  Future<void> _onLoadCategoryCandidates(
    KidsLoadCategoryCandidates event,
    Emitter<KidsState> emit,
  ) async {
    try {
      await _loadCategoryCandidates(event.childId, emit);
    } finally {
      _finish(event, null);
    }
  }

  Future<void> _onLoadAllowedCategories(
    KidsLoadAllowedCategories event,
    Emitter<KidsState> emit,
  ) async {
    try {
      emit(state.copyWith(status: KidsStatus.loading, clearMessages: true));
      final result = await _repository.allowedCategories(event.childId);
      if (isClosed || emit.isDone) return;
      result.when(
        success: (items) => emit(
          state.copyWith(
            status: KidsStatus.loaded,
            overview: {...state.overview, 'allowedCategories': items},
          ),
        ),
        failure: (error) => emit(
          state.copyWith(
            status: KidsStatus.failure,
            errorMessage: UserErrorMessage.from(error),
          ),
        ),
      );
    } finally {
      _finish(event, null);
    }
  }

  Future<void> _onSaveAllowedCategories(
    KidsSaveAllowedCategories event,
    Emitter<KidsState> emit,
  ) async {
    var ok = false;
    try {
      emit(
        state.copyWith(status: KidsStatus.actionLoading, clearMessages: true),
      );
      final result = await _repository.saveAllowedCategories(
        event.childId,
        event.categoryIds,
      );
      if (isClosed || emit.isDone) return;
      switch (result) {
        case Success():
          final refreshed = await _repository.allowedCategories(event.childId);
          if (isClosed || emit.isDone) return;
          refreshed.when(
            success: (items) => emit(
              state.copyWith(
                status: KidsStatus.loaded,
                successMessage: 'Categorías permitidas actualizadas.',
                overview: {...state.overview, 'allowedCategories': items},
              ),
            ),
            failure: (_) => emit(
              state.copyWith(
                status: KidsStatus.loaded,
                successMessage: 'Categorías permitidas actualizadas.',
              ),
            ),
          );
          ok = true;
        case Failure(:final error):
          emit(
            state.copyWith(
              status: KidsStatus.loaded,
              errorMessage: UserErrorMessage.from(error),
            ),
          );
      }
    } finally {
      _finish(event, ok);
    }
  }

  Future<void> _onLinkChild(
    KidsLinkChild event,
    Emitter<KidsState> emit,
  ) async {
    var ok = false;
    try {
      emit(
        state.copyWith(status: KidsStatus.actionLoading, clearMessages: true),
      );
      final result = await _repository.linkChild(
        kidsPublicId: event.kidsPublicId,
        relationshipType: event.relationshipType,
      );
      if (isClosed || emit.isDone) return;
      switch (result) {
        case Success(:final value):
          emit(
            state.copyWith(
              status: KidsStatus.loaded,
              successMessage: 'Hijo vinculado: ${value.fullName}.',
            ),
          );
          ok = true;
          if (isClosed || emit.isDone) return;
          add(KidsLoadChildren());
        case Failure(:final error):
          emit(
            state.copyWith(
              status: KidsStatus.loaded,
              errorMessage: UserErrorMessage.from(error),
            ),
          );
      }
    } finally {
      _finish(event, ok);
    }
  }

  Future<void> _onUploadChildPhoto(
    KidsUploadChildPhoto event,
    Emitter<KidsState> emit,
  ) async {
    var ok = false;
    try {
      emit(
        state.copyWith(status: KidsStatus.actionLoading, clearMessages: true),
      );
      final result = await _repository.uploadChildPhoto(
        childId: event.childId,
        path: event.path,
        fileName: event.fileName,
      );
      if (isClosed || emit.isDone) return;
      switch (result) {
        case Success(:final value):
          emit(
            state.copyWith(
              status: KidsStatus.loaded,
              selectedChild: value,
              successMessage: 'Foto actualizada.',
            ),
          );
          ok = true;
        case Failure(:final error):
          emit(
            state.copyWith(
              status: KidsStatus.loaded,
              errorMessage: UserErrorMessage.from(error),
            ),
          );
      }
    } finally {
      _finish(event, ok);
    }
  }

  Future<void> _onCreateKidAccount(
    KidsCreateKidAccount event,
    Emitter<KidsState> emit,
  ) async {
    var ok = false;
    try {
      emit(
        state.copyWith(status: KidsStatus.actionLoading, clearMessages: true),
      );
      final result = await _repository.createKidAccount(
        childId: event.childId,
        username: event.username,
        pin: event.pin,
      );
      if (isClosed || emit.isDone) return;
      switch (result) {
        case Success():
          await _loadChild(event.childId, emit);
          if (isClosed || emit.isDone) return;
          emit(
            state.copyWith(
              status: KidsStatus.loaded,
              successMessage:
                  'Cuenta de acceso creada. Usuario: ${event.username}',
            ),
          );
          ok = true;
        case Failure(:final error):
          emit(
            state.copyWith(
              status: KidsStatus.loaded,
              errorMessage: UserErrorMessage.from(error),
            ),
          );
      }
    } finally {
      _finish(event, ok);
    }
  }

  Future<void> _onUpdateKidPin(
    KidsUpdateKidPin event,
    Emitter<KidsState> emit,
  ) async {
    var ok = false;
    try {
      emit(
        state.copyWith(status: KidsStatus.actionLoading, clearMessages: true),
      );
      final result = await _repository.updateKidPin(
        childId: event.childId,
        pin: event.pin,
      );
      if (isClosed || emit.isDone) return;
      switch (result) {
        case Success():
          emit(
            state.copyWith(
              status: KidsStatus.loaded,
              successMessage: 'PIN actualizado correctamente.',
            ),
          );
          ok = true;
        case Failure(:final error):
          emit(
            state.copyWith(
              status: KidsStatus.loaded,
              errorMessage: UserErrorMessage.from(error),
            ),
          );
      }
    } finally {
      _finish(event, ok);
    }
  }

  Future<void> _loadChildren(Emitter<KidsState> emit) async {
    emit(state.copyWith(status: KidsStatus.loading, clearMessages: true));
    final result = await _repository.children();
    if (isClosed || emit.isDone) return;
    result.when(
      success: (children) => emit(
        state.copyWith(
          status: children.isEmpty ? KidsStatus.empty : KidsStatus.loaded,
          children: children,
        ),
      ),
      failure: (error) => emit(
        state.copyWith(
          status: KidsStatus.failure,
          errorMessage: UserErrorMessage.from(error),
        ),
      ),
    );
  }

  Future<void> _loadChild(String childId, Emitter<KidsState> emit) async {
    emit(state.copyWith(status: KidsStatus.loading, clearMessages: true));
    final child = await _repository.child(childId);
    if (isClosed || emit.isDone) return;
    final overview = await _repository.childOverview(childId);
    if (isClosed || emit.isDone) return;
    child.when(
      success: (profile) => overview.when(
        success: (data) => emit(
          state.copyWith(
            status: KidsStatus.loaded,
            selectedChild: profile,
            overview: data,
          ),
        ),
        failure: (error) => emit(
          state.copyWith(
            status: KidsStatus.failure,
            selectedChild: profile,
            errorMessage: UserErrorMessage.from(error),
          ),
        ),
      ),
      failure: (error) => emit(
        state.copyWith(
          status: KidsStatus.failure,
          errorMessage: UserErrorMessage.from(error),
        ),
      ),
    );
  }

  Future<void> _loadCategoryCandidates(
    String childId,
    Emitter<KidsState> emit,
  ) async {
    emit(state.copyWith(status: KidsStatus.loading, clearMessages: true));
    final result = await _repository.categoryCandidates(childId);
    if (isClosed || emit.isDone) return;
    result.when(
      success: (items) => emit(
        state.copyWith(
          status: KidsStatus.loaded,
          overview: {...state.overview, 'allowedCategories': items},
        ),
      ),
      failure: (error) => emit(
        state.copyWith(
          status: KidsStatus.failure,
          errorMessage: UserErrorMessage.from(error),
        ),
      ),
    );
  }

  void _finish(KidsEvent event, Object? value) {
    if (!event.completer.isCompleted) event.completer.complete(value);
  }
}
