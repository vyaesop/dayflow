// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Spanish Castilian (`es`).
class AppLocalizationsEs extends AppLocalizations {
  AppLocalizationsEs([String locale = 'es']) : super(locale);

  @override
  String get appTitle => 'Dayflow';

  @override
  String get commonCancel => 'Cancelar';

  @override
  String get commonSave => 'Guardar';

  @override
  String get commonSaved => 'Guardado';

  @override
  String get commonDelete => 'Eliminar';

  @override
  String get commonConfirm => 'Confirmar';

  @override
  String get commonDone => 'Listo';

  @override
  String get commonAdd => 'Añadir';

  @override
  String get commonCreate => 'Crear';

  @override
  String get commonRename => 'Renombrar';

  @override
  String get commonDuplicate => 'Duplicar';

  @override
  String get commonArchive => 'Archivar';

  @override
  String get commonRestore => 'Restaurar';

  @override
  String get commonClose => 'Cerrar';

  @override
  String get commonTryAgain => 'Reintentar';

  @override
  String get commonNext => 'Siguiente';

  @override
  String get commonBack => 'Atrás';

  @override
  String get commonEdit => 'Editar';

  @override
  String get commonSearch => 'Buscar';

  @override
  String get commonOk => 'Aceptar';

  @override
  String get commonRemove => 'Quitar';

  @override
  String get commonCopy => 'Copiar';

  @override
  String get commonApply => 'Aplicar';

  @override
  String get commonClear => 'Borrar';

  @override
  String get commonSelectAll => 'Seleccionar todo';

  @override
  String get commonMore => 'Más';

  @override
  String get commonOpen => 'Abrir';

  @override
  String get commonSend => 'Enviar';

  @override
  String get commonSkip => 'Omitir';

  @override
  String get commonContinue => 'Continuar';

  @override
  String get commonShowMore => 'Mostrar más';

  @override
  String get commonNone => 'Ninguno';

  @override
  String get commonUntitled => 'Sin título';

  @override
  String get commonSomeone => 'Alguien';

  @override
  String get commonSomethingWentWrong => 'Algo salió mal. Inténtalo de nuevo.';

  @override
  String get navHome => 'Inicio';

  @override
  String get navMyWork => 'Mi trabajo';

  @override
  String get navNotifications => 'Notificaciones';

  @override
  String get navMore => 'Más';

  @override
  String get navSearch => 'Buscar';

  @override
  String navUpdateFeed(String update, String updates, String updateCap) {
    return 'Feed de $updates';
  }

  @override
  String get navFavorites => 'Favoritos';

  @override
  String navWorkspaces(String workspacesCap) {
    return '$workspacesCap';
  }

  @override
  String get navSettings => 'Configuración';

  @override
  String get languageTitle => 'Idioma';

  @override
  String get languageSystem => 'Idioma del dispositivo';

  @override
  String get languageEnglish => 'English';

  @override
  String get languageSpanish => 'Español';

  @override
  String get languageChinese => '中文';

  @override
  String get languageSaved => 'Idioma actualizado';

  @override
  String get timeJustNow => 'justo ahora';

  @override
  String timeMinutesAgo(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'hace $count minutos',
      one: 'hace 1 minuto',
    );
    return '$_temp0';
  }

  @override
  String timeHoursAgo(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'hace $count horas',
      one: 'hace 1 hora',
    );
    return '$_temp0';
  }

  @override
  String timeDaysAgo(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'hace $count días',
      one: 'hace 1 día',
    );
    return '$_temp0';
  }

  @override
  String timeMinutesShort(int count) {
    return '$count min';
  }

  @override
  String timeHoursShort(int count) {
    return '$count h';
  }

  @override
  String timeDaysShort(int count) {
    return '$count d';
  }

  @override
  String get timeYesterday => 'ayer';

  @override
  String get timeToday => 'Hoy';

  @override
  String get timeTomorrow => 'Mañana';

  @override
  String get authAccountPickerTitle => 'Elige una cuenta para iniciar sesión';

  @override
  String authAccountPickerSubtitle(String email) {
    return 'Encontramos varias cuentas vinculadas a\n$email';
  }

  @override
  String authAccountLastUsed(String time) {
    return 'Último uso: $time';
  }

  @override
  String get authCreateAccountTitle => 'Vamos a crear tu cuenta';

  @override
  String authCreateAccountSubtitle(String email) {
    return 'Introduce tu nombre y una contraseña para crear una cuenta para\n$email';
  }

  @override
  String get authFullNameLabel => 'Tu nombre completo';

  @override
  String get authCreatePasswordLabel => 'Crea una contraseña (8+ caracteres)';

  @override
  String get authEmailSignupTitle => 'Crear cuenta nueva';

  @override
  String get authEmailLoginTitle => 'Inicia sesión en tu cuenta';

  @override
  String get authHelp => 'Ayuda';

  @override
  String get authContinueWithTelegram => 'Continuar con Telegram';

  @override
  String get authTelegramEmailTitle => 'Ya casi está';

  @override
  String get authTelegramEmailBlurb =>
      'Telegram no comparte tu correo electrónico. Introdúcelo una vez y te enviaremos un código para confirmarlo; después bastará con Telegram para iniciar sesión.';

  @override
  String get authTelegramOpened =>
      'Termina de iniciar sesión con Telegram en el navegador. Volverás aquí automáticamente.';

  @override
  String get authOr => 'o';

  @override
  String get authEmailLabel => 'Correo electrónico';

  @override
  String get authEmailHint => 'Introduce tu correo electrónico del trabajo';

  @override
  String get authCreateAccountButton => 'Crear cuenta';

  @override
  String get authContinueWithEmail => 'Continuar con correo electrónico';

  @override
  String get authOtpTitle => 'Te enviamos un correo electrónico';

  @override
  String authOtpSubtitle(String email) {
    return 'Introduce el código de verificación que enviamos a\n$email';
  }

  @override
  String authOtpDevCode(String code) {
    return 'Código de desarrollo: $code';
  }

  @override
  String authOtpResendIn(int seconds) {
    return '¿No recibiste el correo? Reenviar ($seconds s)';
  }

  @override
  String get authOtpResend => 'Enviar el código de nuevo';

  @override
  String get authPasswordTitle => 'Introduce tu contraseña';

  @override
  String authLoggingInAs(String email) {
    return 'Iniciando sesión como\n$email';
  }

  @override
  String get authPasswordLabel => 'Contraseña';

  @override
  String get authLogIn => 'Iniciar sesión';

  @override
  String get authEmailCodeInstead =>
      'Enviarme un código de un solo uso por correo';

  @override
  String get onboardingDoneTitle => '¡Listo!';

  @override
  String onboardingDoneSubtitle(String workspace, String workspaceCap) {
    return 'Tu $workspace está listo.\nPongamos tu trabajo en marcha.';
  }

  @override
  String get onboardingStartExploring => 'Empezar a explorar';

  @override
  String get onboardingNotificationsTitle =>
      'Permite las notificaciones para saber cuándo te mencionan';

  @override
  String get onboardingNotificationsSubtitle =>
      'Puedes pausarlas o desactivarlas en cualquier momento';

  @override
  String onboardingHereFor(String slot) {
    return 'Estoy aquí por $slot';
  }

  @override
  String onboardingWantToManage(String slot) {
    return 'Quiero gestionar $slot';
  }

  @override
  String onboardingMainlyWorkOn(String slot) {
    return 'y trabajo principalmente en $slot';
  }

  @override
  String get onboardingUseForWork => 'Trabajo';

  @override
  String get onboardingUseForPersonal => 'Personal';

  @override
  String get onboardingUseForSchool => 'Estudios';

  @override
  String get onboardingManageMoreWorkflows => 'Más flujos de trabajo';

  @override
  String get onboardingManageConstruction => 'Construcción';

  @override
  String get onboardingManageOperations => 'Operaciones';

  @override
  String get onboardingManageProductManagement => 'Gestión de productos';

  @override
  String get onboardingManageHrRecruiting => 'RR. HH. y selección de personal';

  @override
  String get onboardingWorkTaskManagement => 'Gestión de tareas';

  @override
  String get onboardingWorkBusinessOperations => 'Operaciones comerciales';

  @override
  String get onboardingWorkClientProjects => 'Proyectos de clientes';

  @override
  String get onboardingWorkContentCalendar => 'Calendario de contenidos';

  @override
  String get onboardingWorkEventManagement => 'Gestión de eventos';

  @override
  String get onboardingWorkDigitalAssetManagement =>
      'Gestión de activos digitales';

  @override
  String get onboardingWorkRequestsAndApprovals => 'Solicitudes y aprobaciones';

  @override
  String get onboardingWorkResourceManagement => 'Gestión de recursos';

  @override
  String get onboardingWorkPortfolioManagement => 'Gestión de portafolios';

  @override
  String get onboardingWorkGoalsAndStrategy => 'Objetivos y estrategia';

  @override
  String get onboardingTermsNotice =>
      'Al registrarte, aceptas los Términos de uso y la Política de privacidad';

  @override
  String get onboardingCreateAccount => 'Crea tu cuenta';

  @override
  String get welcomeTagline => 'Haz tu trabajo cuando quieras, donde quieras';

  @override
  String get welcomeCreateAccount => 'Crear cuenta nueva';

  @override
  String get inviteJoining => 'Uniéndote al equipo…';

  @override
  String get inviteFailedTitle => 'No se pudo usar esta invitación';

  @override
  String get inviteGoHome => 'Ir a Inicio';

  @override
  String get inviteJoinedTeam => '¡Te uniste al equipo!';

  @override
  String inviteWelcomeTo(String account) {
    return '¡Te damos la bienvenida a $account!';
  }

  @override
  String inviteAllSet(String boards, String boardsCap) {
    return 'Todo listo: los $boards del equipo te esperan.';
  }

  @override
  String get inviteTakeMeThere => 'Llévame allí';

  @override
  String get supportTitle => 'Ayuda y soporte';

  @override
  String get supportFaqHeader => 'Preguntas frecuentes';

  @override
  String get supportFaqInviteQuestion => '¿Cómo invito a mi equipo?';

  @override
  String get supportFaqInviteAnswer =>
      'Abre Más → Miembros e invitaciones e introduce su correo electrónico. Recibirán un enlace de invitación por correo; al abrirlo en un teléfono con Dayflow instalado, se unirán directamente a tu cuenta.';

  @override
  String supportFaqBoardTypesQuestion(String board, String boardCap) {
    return '¿Qué diferencia hay entre los tipos de $board?';
  }

  @override
  String supportFaqBoardTypesAnswer(
    String boards,
    String boardsCap,
    String board,
    String boardCap,
  ) {
    return 'Los $boards principales son visibles para todos en la cuenta. Los $boards privados y compartibles solo son visibles para los miembros del $board y los administradores de la cuenta.';
  }

  @override
  String get supportFaqNotificationsQuestion =>
      '¿De dónde vienen mis notificaciones?';

  @override
  String supportFaqNotificationsAnswer(
    String update,
    String updateCap,
    String item,
    String itemCap,
  ) {
    return 'Recibes una notificación cuando alguien te @menciona, responde a tu $update o te asigna un $item. Puedes desactivar el envío por correo en Configuración → Notificaciones.';
  }

  @override
  String get supportFaqMyWorkQuestion =>
      '¿Cómo organiza Mi trabajo sus secciones?';

  @override
  String supportFaqMyWorkAnswer(
    String item,
    String itemCap,
    String boards,
    String boardsCap,
  ) {
    return 'Mi trabajo reúne cada $item que tienes asignado mediante una columna de personas en todos los $boards que puedes ver, agrupado por la fecha del $item: vencidos, hoy, esta semana, más adelante o sin fecha.';
  }

  @override
  String get supportFaqOfflineQuestion => '¿Puedo usar Dayflow sin conexión?';

  @override
  String supportFaqOfflineAnswer(String boards, String boardsCap) {
    return 'Dayflow necesita conexión para cargar y guardar el trabajo. Si se corta la conexión de actualizaciones en vivo, los $boards se actualizan automáticamente cada medio minuto hasta que se recupere.';
  }

  @override
  String supportFaqExportQuestion(String board, String boardCap) {
    return '¿Cómo exporto un $board?';
  }

  @override
  String supportFaqExportAnswer(
    String board,
    String boardCap,
    String group,
    String groupCap,
    String item,
    String itemCap,
  ) {
    return 'Abre el $board, toca el menú ⋮ y elige “Exportar a CSV”. El archivo incluye cada $group, $item y columna.';
  }

  @override
  String get supportStillStuck => '¿Sigues con problemas?';

  @override
  String get supportContactUs => 'Contáctanos';

  @override
  String get supportContactHint => 'Cuéntanos qué pasó o qué necesitas';

  @override
  String get supportMessageSent => 'Gracias, tu mensaje se envió';

  @override
  String get supportContactSubtitle =>
      'Informa de un problema o haz una pregunta: le llegará al equipo.';

  @override
  String moreAccountRole(String account, String role) {
    return '$account · $role';
  }

  @override
  String moreUpdateFeed(String update, String updateCap) {
    return 'Feed de $update';
  }

  @override
  String moreNewBoard(String board) {
    return 'Nuevo $board';
  }

  @override
  String get moreMembers => 'Miembros e invitaciones';

  @override
  String get moreArchive => 'Archivo y papelera';

  @override
  String get moreAcceptInvite => 'Aceptar una invitación';

  @override
  String get moreAcceptInviteBody =>
      'Pega el enlace de invitación que recibiste.';

  @override
  String get moreJoin => 'Unirme';

  @override
  String moreJoinedAs(String account, String role) {
    return 'Te uniste a $account como $role';
  }

  @override
  String get widgetShowPassword => 'Mostrar contraseña';

  @override
  String get widgetHidePassword => 'Ocultar contraseña';

  @override
  String get settingsYourName => 'Tu nombre';

  @override
  String get settingsPhotoUpdated => 'Foto de perfil actualizada';

  @override
  String get settingsChangePhoto => 'Cambiar foto de perfil';

  @override
  String get settingsChangePassword => 'Cambiar contraseña';

  @override
  String get settingsCurrentPassword => 'Contraseña actual';

  @override
  String get settingsNewPassword => 'Nueva contraseña (8+ caracteres)';

  @override
  String get settingsChangePasswordNote =>
      'Al cambiar la contraseña se cerrarán tus demás sesiones.';

  @override
  String get settingsChange => 'Cambiar';

  @override
  String get settingsPasswordChanged => 'Contraseña cambiada';

  @override
  String get settingsSendFeedback => 'Enviar comentarios';

  @override
  String get settingsFeedbackHint => '¿Qué tienes en mente?';

  @override
  String get settingsFeedbackSent => 'Tu solicitud se envió';

  @override
  String settingsDeleteAccountTitle(String name) {
    return '¿Eliminar $name?';
  }

  @override
  String settingsDeleteAccountBody(int days, String boards, String items) {
    String _temp0 = intl.Intl.pluralLogic(
      days,
      locale: localeName,
      other: '$days días',
      one: '1 día',
    );
    return 'Todo lo que hay en esta cuenta ($boards, $items, archivos y miembros) se eliminará de forma permanente en $_temp0. Hasta entonces, cualquier administrador puede cancelarlo desde esta pantalla.';
  }

  @override
  String get settingsKeepAccount => 'Conservar cuenta';

  @override
  String get settingsScheduleDeletion => 'Programar eliminación';

  @override
  String settingsDeletionScheduled(int days) {
    String _temp0 = intl.Intl.pluralLogic(
      days,
      locale: localeName,
      other:
          'Eliminación programada: puedes cancelarla durante los próximos $days días',
      one: 'Eliminación programada: puedes cancelarla durante el próximo día',
    );
    return '$_temp0';
  }

  @override
  String get settingsDeletionCancelled =>
      'Eliminación cancelada: la cuenta se conserva';

  @override
  String get settingsSetStatus => 'Establece tu estado';

  @override
  String get settingsStatusNone => 'Sin estado';

  @override
  String get settingsStatusWorkingFromHome => 'Trabajando desde casa';

  @override
  String get settingsStatusOutSick => 'De baja por enfermedad';

  @override
  String get settingsStatusOnBreak => 'En un descanso';

  @override
  String get settingsStatusOutOfOffice => 'Fuera de la oficina';

  @override
  String get settingsStatusWorkingOutside => 'Trabajando fuera';

  @override
  String get settingsStatusFamilyTime => 'Tiempo en familia';

  @override
  String get settingsStatusDoNotDisturb => 'No molestar';

  @override
  String get settingsRoleAdmin => 'Administrador';

  @override
  String get settingsRoleMember => 'Miembro';

  @override
  String get settingsRoleViewer => 'Lector';

  @override
  String get settingsRoleGuest => 'Invitado';

  @override
  String get settingsProfile => 'Perfil';

  @override
  String get settingsName => 'Nombre';

  @override
  String get settingsStatus => 'Estado';

  @override
  String get settingsEmail => 'Correo electrónico';

  @override
  String get settingsPassword => 'Contraseña';

  @override
  String get settingsNotificationsSection => 'Notificaciones';

  @override
  String get settingsPushNotifications => 'Notificaciones push';

  @override
  String get settingsPushNotificationsSubtitle =>
      'Menciones, asignaciones y respuestas';

  @override
  String get settingsEmailNotifications => 'Notificaciones por correo';

  @override
  String get settingsEmailNotificationsSubtitle => 'Un resumen cuando no estás';

  @override
  String get settingsPreferences => 'Preferencias';

  @override
  String get settingsSupport => 'Soporte';

  @override
  String get settingsAccount => 'Cuenta';

  @override
  String get settingsYourRole => 'Tu rol';

  @override
  String get settingsMembers => 'Miembros';

  @override
  String get settingsManage => 'Gestionar';

  @override
  String get settingsSwitchAccount => 'Cambiar de cuenta';

  @override
  String settingsSwitchedTo(String name) {
    return 'Cambiaste a $name';
  }

  @override
  String get settingsDangerZone => 'Zona de peligro';

  @override
  String get settingsDeleteThisAccount => 'Eliminar esta cuenta';

  @override
  String settingsGracePeriod(int days) {
    String _temp0 = intl.Intl.pluralLogic(
      days,
      locale: localeName,
      other: '$days días de gracia',
      one: '1 día de gracia',
    );
    return '$_temp0';
  }

  @override
  String settingsDeletionDate(String date) {
    return 'Esta cuenta se eliminará de forma permanente el $date.';
  }

  @override
  String get settingsCancelDeletion => 'Cancelar eliminación';

  @override
  String get settingsLogOut => 'Cerrar sesión';

  @override
  String get boardViewTypeTable => 'Tabla';

  @override
  String get boardViewTypeList => 'Lista';

  @override
  String get boardViewTypeKanban => 'Kanban';

  @override
  String get boardViewTypeCalendar => 'Calendario';

  @override
  String get boardViewTypeDashboard => 'Panel';

  @override
  String get boardTableViewTooltip => 'Vista de tabla';

  @override
  String get boardBackToTable => 'Volver a la tabla';

  @override
  String boardViewSubtitleItems(
    String view,
    int count,
    String item,
    String items,
  ) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count $items',
      one: '1 $item',
    );
    return '$view · $_temp0';
  }

  @override
  String boardViewOnlyToast(String board, String boardCap) {
    return 'Solo puedes ver este $board';
  }

  @override
  String get boardFieldName => 'Nombre';

  @override
  String get boardViewsTitle => 'Vistas';

  @override
  String get boardNewView => 'Nueva vista';

  @override
  String boardNoSavedViews(String item, String itemCap) {
    return 'Aún no hay vistas guardadas. La tabla muestra cada $item.';
  }

  @override
  String get boardViewOptions => 'Opciones de la vista';

  @override
  String get boardViewSetDefault => 'Establecer como predeterminada';

  @override
  String boardViewKeepOne(String board, String boardCap) {
    return 'Un $board conserva al menos una vista';
  }

  @override
  String get boardRenameView => 'Renombrar vista';

  @override
  String boardDeleteViewTitle(String name) {
    return '¿Eliminar «$name»?';
  }

  @override
  String boardDeleteViewBody(String items, String itemsCap) {
    return 'Se perderán sus filtros, orden y ajustes de columnas. Los $items no se verán afectados.';
  }

  @override
  String get boardCreateView => 'Crear vista';

  @override
  String get boardDuplicateModeStructure => 'Solo la estructura';

  @override
  String boardDuplicateModeStructureBlurb(
    String groups,
    String groupsCap,
    String items,
    String itemsCap,
  ) {
    return 'Columnas, $groups y vistas, sin $items';
  }

  @override
  String boardDuplicateModeItems(String items, String itemsCap) {
    return 'Estructura y $items';
  }

  @override
  String boardDuplicateModeItemsBlurb(
    String item,
    String itemCap,
    String subitem,
    String subitemCap,
  ) {
    return 'Todo lo anterior más cada $item y $subitem';
  }

  @override
  String boardDuplicateModeItemsAndUpdates(
    String items,
    String itemsCap,
    String updates,
    String updatesCap,
  ) {
    return 'Estructura, $items y $updates';
  }

  @override
  String boardDuplicateModeItemsAndUpdatesBlurb(String item, String itemCap) {
    return 'También copia la conversación de cada $item';
  }

  @override
  String boardDuplicatedAs(String name) {
    return 'Duplicado como «$name»';
  }

  @override
  String boardDuplicateCopyName(String name) {
    return '$name (copia)';
  }

  @override
  String boardDuplicateTitle(String board, String boardCap) {
    return 'Duplicar $board';
  }

  @override
  String get boardDuplicateWhatToCopy => 'Qué copiar';

  @override
  String get boardSavedAsTemplate => 'Guardado como plantilla';

  @override
  String get boardSaveAsTemplateTitle => 'Guardar como plantilla';

  @override
  String boardSaveAsTemplateSubtitle(String board, String boardCap) {
    return 'Cualquier persona de tu cuenta podrá crear un $board a partir de ella';
  }

  @override
  String get boardTemplateNameLabel => 'Nombre de la plantilla';

  @override
  String get boardTemplateDescriptionLabel => 'Descripción (opcional)';

  @override
  String boardTemplateIncludeItems(String items, String itemsCap) {
    return 'Incluir $items';
  }

  @override
  String boardTemplateNoItems(
    String board,
    String boardCap,
    String items,
    String itemsCap,
  ) {
    return 'Este $board aún no tiene $items';
  }

  @override
  String boardTemplateCopiesItems(
    int count,
    String item,
    String subitems,
    String updates,
    String items,
  ) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          'Copia $count $items como filas de ejemplo (sin $subitems ni $updates)',
      one: 'Copia 1 $item como fila de ejemplo (sin $subitems ni $updates)',
    );
    return '$_temp0';
  }

  @override
  String get boardSaveTemplateButton => 'Guardar plantilla';

  @override
  String boardMovedTo(String board) {
    return 'Movido a $board';
  }

  @override
  String boardMoveToAnotherBoard(String board, String boardCap) {
    return 'Mover a otro $board';
  }

  @override
  String boardQuotedName(String name) {
    return '«$name»';
  }

  @override
  String boardSearchBoards(String boards, String boardsCap) {
    return 'Buscar $boards';
  }

  @override
  String boardMoveNoOtherBoard(
    String board,
    String boardCap,
    String item,
    String itemCap,
  ) {
    return 'No hay otro $board al que mover este $item.';
  }

  @override
  String boardMoveNoBoardsMatch(String query, String boards, String boardsCap) {
    return 'No hay $boards que coincidan con «$query».';
  }

  @override
  String boardMoveToTitle(String board) {
    return 'Mover a $board';
  }

  @override
  String boardMoveGroup(String group, String groupCap) {
    return '$groupCap';
  }

  @override
  String boardMoveTargetNoGroups(
    String board,
    String boardCap,
    String groups,
    String groupsCap,
  ) {
    return 'Ese $board aún no tiene $groups.';
  }

  @override
  String get boardMoveWhatMoves => 'Qué se mueve';

  @override
  String boardMoveNoValues(String item, String itemCap) {
    return 'Se mueve el nombre del $item; no tiene valores de columna que trasladar.';
  }

  @override
  String boardMoveColumnLost(String column) {
    return 'Se perderá $column';
  }

  @override
  String boardMoveNoMatchingColumn(String type, String board) {
    return 'No hay ninguna columna de tipo $type en $board';
  }

  @override
  String boardMoveSubitems(
    int count,
    String subitem,
    String board,
    String subitems,
  ) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          '$count $subitems se mueven con él y se asignan a las columnas de $subitems del $board de destino.',
      one:
          '1 $subitem se mueve con él y se asigna a las columnas de $subitems del $board de destino.',
    );
    return '$_temp0';
  }

  @override
  String boardMoveTravels(
    String updates,
    String updatesCap,
    String item,
    String itemCap,
  ) {
    return 'Las $updates, los archivos y la actividad viajan con el $item.';
  }

  @override
  String get boardMove => 'Mover';

  @override
  String get boardColumnTypeStatus => 'estado';

  @override
  String get boardColumnTypePeople => 'personas';

  @override
  String get boardColumnTypeDate => 'fecha';

  @override
  String get boardColumnTypeTimeline => 'cronograma';

  @override
  String get boardColumnTypeText => 'texto';

  @override
  String get boardColumnTypeLongText => 'texto largo';

  @override
  String get boardColumnTypeNumber => 'número';

  @override
  String get boardColumnTypeCheckbox => 'casilla';

  @override
  String get boardColumnTypeDropdown => 'desplegable';

  @override
  String get boardColumnTypeTags => 'etiquetas';

  @override
  String get boardColumnTypeLink => 'enlace';

  @override
  String get boardColumnTypeEmail => 'correo electrónico';

  @override
  String get boardColumnTypePhone => 'teléfono';

  @override
  String get boardColumnTypeLocation => 'ubicación';

  @override
  String get boardColumnTypeFiles => 'archivos';

  @override
  String get boardColumnTypeRating => 'valoración';

  @override
  String get boardColumnTypeVote => 'votación';

  @override
  String boardColumnTypeItemId(String item, String itemCap) {
    return 'ID de $item';
  }

  @override
  String get boardColumnTypeCreationLog => 'registro de creación';

  @override
  String get boardColumnTypeLastUpdated => 'última actualización';

  @override
  String get boardColumnTypeAutoNumber => 'numeración automática';

  @override
  String get boardKanbanLanesBy => 'Carriles por';

  @override
  String get boardKanbanFilteredByView => 'Filtrado por la vista';

  @override
  String boardKanbanNoValueLane(String column) {
    return 'Sin $column';
  }

  @override
  String get boardKanbanDropHere => 'Suelta aquí';

  @override
  String get boardKanbanEmptyLane => 'Vacío';

  @override
  String get boardKanbanNoStatusTitle => 'No hay columna de estado';

  @override
  String get boardKanbanNoStatusBody =>
      'Los carriles del Kanban salen de una columna de estado o desplegable.\nAñade una en la vista de tabla para usarlo.';

  @override
  String get boardCalendarDatesFrom => 'Fechas de';

  @override
  String boardCalendarSelectDay(String items, String itemsCap) {
    return 'Selecciona un día para ver sus $items';
  }

  @override
  String boardCalendarNothingDue(String date) {
    return 'Nada pendiente el $date';
  }

  @override
  String get boardCalendarPreviousMonth => 'Mes anterior';

  @override
  String get boardCalendarNextMonth => 'Mes siguiente';

  @override
  String get boardCalendarNoDateTitle => 'No hay columna de fecha';

  @override
  String boardCalendarNoDateBody(String items, String itemsCap) {
    return 'El calendario coloca los $items según su columna de fecha.\nAñade una en la vista de tabla para usarlo.';
  }

  @override
  String get boardDashboardEmptyTitle => 'Aún no hay nada que mostrar';

  @override
  String boardDashboardEmptyBody(
    String items,
    String itemsCap,
    String board,
    String boardCap,
  ) {
    return 'Añade $items al $board y este panel se completará solo.';
  }

  @override
  String boardDashboardItems(String items, String itemsCap) {
    return '$itemsCap';
  }

  @override
  String get boardDashboardDone => 'Hecho';

  @override
  String boardDashboardDoneOf(int done, int total) {
    return '$done de $total';
  }

  @override
  String get boardDashboardOverdue => 'Vencidos';

  @override
  String get boardDashboardStatus => 'Estado';

  @override
  String boardDashboardItemsPerGroup(
    String items,
    String itemsCap,
    String group,
    String groupCap,
  ) {
    return '$itemsCap por $group';
  }

  @override
  String get boardDashboardNumbers => 'Números';

  @override
  String boardDashboardSum(String value) {
    return 'Σ $value';
  }

  @override
  String boardDashboardAverage(String value) {
    return 'media $value';
  }

  @override
  String get boardDashboardComingUp => 'Próximamente';

  @override
  String boardDashboardNothingScheduled(String items, String itemsCap) {
    return 'No hay nada programado: los $items con fecha aparecen aquí.';
  }

  @override
  String get boardTypeMain => 'Principal';

  @override
  String get boardTypeMainDescription =>
      'Visible para todas las personas de tu cuenta';

  @override
  String get boardTypePrivate => 'Privado';

  @override
  String get boardTypePrivateDescription =>
      'Solo pueden verlo las personas que invites';

  @override
  String get boardTypeShareable => 'Compartible';

  @override
  String boardTypeShareableDescription(String board, String boardCap) {
    return 'Solo por invitación: el tipo de $board al que pueden unirse los invitados';
  }

  @override
  String boardDeleteTemplateTitle(String name) {
    return '¿Eliminar la plantilla «$name»?';
  }

  @override
  String boardDeleteTemplateBody(String boards, String boardsCap) {
    return 'Los $boards ya creados a partir de ella no se verán afectados.';
  }

  @override
  String get boardTemplateDeleted => 'Plantilla eliminada';

  @override
  String boardNewBoardTitle(String board) {
    return 'Nuevo $board';
  }

  @override
  String boardNameLabel(String board, String boardCap) {
    return 'Nombre del $board';
  }

  @override
  String get boardNameHint => 'p. ej., Seguimiento de campañas';

  @override
  String boardWorkspaceLabel(String workspaceCap) {
    return '$workspaceCap';
  }

  @override
  String get boardPrivacy => 'Privacidad';

  @override
  String get boardStartFromTemplate => 'Empezar con una plantilla';

  @override
  String get boardYourTemplates => 'Tus plantillas';

  @override
  String boardYourTemplatesSubtitle(String boards, String boardsCap) {
    return 'Guardadas desde $boards de esta cuenta';
  }

  @override
  String boardCreateBoard(String board) {
    return 'Crear $board';
  }

  @override
  String boardTemplateColumnCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count columnas',
      one: '1 columna',
    );
    return '$_temp0';
  }

  @override
  String boardTemplateGroupCount(int count, String group, String groups) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count $groups',
      one: '1 $group',
    );
    return '$_temp0';
  }

  @override
  String boardTemplateItemCount(int count, String item, String items) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count $items',
      one: '1 $item',
    );
    return '$_temp0';
  }

  @override
  String boardTemplateBy(String name) {
    return 'de $name';
  }

  @override
  String get boardTemplateCustom => 'Personalizada';

  @override
  String get boardTemplateOptions => 'Opciones de la plantilla';

  @override
  String get boardDeleteTemplate => 'Eliminar plantilla';

  @override
  String get boardBatchSetStatus => 'Definir estado';

  @override
  String get boardBatchAssign => 'Asignar';

  @override
  String get boardPeoplePickerTitle => 'Personas';

  @override
  String get boardPeoplePickerMe => 'Yo';

  @override
  String get boardPeoplePickerMeSubtitle => 'Quien esté mirando la vista';

  @override
  String boardPeoplePickerEmpty(String board, String boardCap) {
    return 'Aún no se ha añadido a nadie a este $board.';
  }

  @override
  String boardSubitemToggle(
    int count,
    int done,
    String subitem,
    String subitems,
  ) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count $subitems',
      one: '1 $subitem',
    );
    return '$_temp0 · $done hechos';
  }

  @override
  String boardAddSubitem(String subitem) {
    return 'Añadir $subitem';
  }

  @override
  String boardSubitemOptions(String subitem, String subitemCap) {
    return 'Opciones del $subitem';
  }

  @override
  String get boardRoleOwner => 'Propietario';

  @override
  String boardRoleOwnerDescription(String board, String boardCap) {
    return 'Gestiona los miembros, la configuración y el tipo de $board';
  }

  @override
  String get boardRoleMember => 'Miembro';

  @override
  String boardRoleMemberDescription(String board, String boardCap) {
    return 'Edita todo lo del $board';
  }

  @override
  String get boardRoleViewer => 'Lector';

  @override
  String boardRoleViewerDescription(String board, String boardCap) {
    return 'Solo lectura en este $board';
  }

  @override
  String get boardRolePillOwner => 'propietario';

  @override
  String get boardRolePillMember => 'miembro';

  @override
  String get boardRolePillViewer => 'lector';

  @override
  String boardMembersEveryoneAdded(String board, String boardCap) {
    return 'Todas las personas de la cuenta ya están en este $board';
  }

  @override
  String boardMembersAddToBoard(String board, String boardCap) {
    return 'Añadir al $board';
  }

  @override
  String boardMembersCannotOwn(String boards, String boardsCap) {
    return 'Los lectores y los invitados de la cuenta no pueden ser propietarios de $boards';
  }

  @override
  String boardMembersLeave(String board, String boardCap) {
    return 'Salir del $board';
  }

  @override
  String boardMembersRemove(String board, String boardCap) {
    return 'Quitar del $board';
  }

  @override
  String boardMembersYouLeft(String board, String boardCap) {
    return 'Saliste del $board';
  }

  @override
  String boardMembersTitle(String board, String boardCap) {
    return 'Miembros del $board';
  }

  @override
  String get boardMembersAddSomeone => 'Añadir a alguien';

  @override
  String boardMembersManageHint(String board, String boardCap) {
    return 'Solo los propietarios del $board y los administradores de la cuenta pueden cambiar esta lista.';
  }

  @override
  String boardMembersYou(String name) {
    return '$name (tú)';
  }

  @override
  String boardDiscussionTitle(String board, String boardCap) {
    return 'Conversación del $board';
  }

  @override
  String boardDiscussionEmptyTitle(String board, String boardCap) {
    return 'Empieza la conversación sobre este $board';
  }

  @override
  String boardDiscussionEmptyBody(
    String updates,
    String updatesCap,
    String board,
    String boardCap,
    String item,
    String itemCap,
  ) {
    return 'Las $updates de aquí tratan sobre el $board en general,\nno sobre un solo $item.';
  }

  @override
  String boardDiscussionHint(String board, String boardCap) {
    return 'Escribe en el $board… (@nombre para mencionar)';
  }

  @override
  String get boardDiscussionReplyHint => 'Escribe una respuesta…';

  @override
  String get boardQuickFilters => 'Filtros rápidos';

  @override
  String get boardFilterPerson => 'Persona';

  @override
  String get cellEmailTooLong => 'El correo es demasiado largo';

  @override
  String get cellEmailInvalid => 'Introduce un correo electrónico válido';

  @override
  String get cellPhoneInvalid => 'Introduce un número de teléfono válido';

  @override
  String cellReadOnly(String column) {
    return '$column se rellena automáticamente';
  }

  @override
  String cellSelectDate(String column) {
    return 'Selecciona $column';
  }

  @override
  String get cellEnterNumber => 'Introduce un número';

  @override
  String get cellLinkInvalid => 'Introduce una URL completa http(s)';

  @override
  String get cellLocationHint => 'Dirección o lugar';

  @override
  String get cellAddOptionsFirst => 'Primero añade opciones a esta columna';

  @override
  String get cellSignInToVote => 'Inicia sesión para votar';

  @override
  String cellOpenItemForFiles(String item, String itemCap) {
    return 'Abre el $item para gestionar sus archivos';
  }

  @override
  String cellNotEditable(String column) {
    return '$column aún no se puede editar';
  }

  @override
  String cellNoBoardMembers(String board, String boardCap) {
    return 'Todavía no se ha añadido a nadie a este $board.';
  }

  @override
  String get cellAddTime => 'Añadir hora';

  @override
  String cellTimeValue(String time) {
    return 'Hora: $time';
  }

  @override
  String get cellOptional => 'Opcional';

  @override
  String get cellRemoveTime => 'Quitar hora';

  @override
  String cellLongTextTooLong(int max) {
    final intl.NumberFormat maxNumberFormat = intl.NumberFormat.decimalPattern(
      localeName,
    );
    final String maxString = maxNumberFormat.format(max);

    return 'No superes los $maxString caracteres';
  }

  @override
  String get cellLongTextHint => 'Escribe algo…';

  @override
  String get cellCountryCodeInvalid => 'Usa un código de 2 letras (p. ej., ES)';

  @override
  String get cellCountry => 'País';

  @override
  String get cellPhone => 'Teléfono';

  @override
  String cellRatingOf(int value, int max) {
    return '$value de $max';
  }

  @override
  String get cellRatingHint => 'Toca una estrella para valorar';

  @override
  String cellRatingCurrent(int value, int max) {
    return '$value de $max: toca de nuevo para borrar';
  }

  @override
  String get cellTimelineSelectStart => 'Selecciona el inicio';

  @override
  String get cellTimelineSelectEnd => 'Selecciona el fin';

  @override
  String get cellTimelinePickStart => 'Elige una fecha de inicio';

  @override
  String get cellTimelineEndBeforeStart =>
      'El fin debe ser igual o posterior al inicio';

  @override
  String get cellPickDate => 'Elegir fecha';

  @override
  String get cellTimelineStart => 'Inicio';

  @override
  String get cellTimelineEnd => 'Fin';

  @override
  String get cellNoFiles => 'Todavía no hay archivos.';

  @override
  String get cellAddFile => 'Añadir archivo';

  @override
  String cellFileCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count archivos',
      one: '1 archivo',
    );
    return '$_temp0';
  }

  @override
  String get cellChecked => 'Hecho';

  @override
  String get cellStatusNone => 'Sin estado';

  @override
  String get cellColorBlue => 'Azul';

  @override
  String get cellColorPurple => 'Morado';

  @override
  String get cellColorGreen => 'Verde';

  @override
  String get cellColorPink => 'Rosa';

  @override
  String get cellColorAmber => 'Ámbar';

  @override
  String get cellColorRed => 'Rojo';

  @override
  String get cellColorTeal => 'Verde azulado';

  @override
  String get cellColorIndigo => 'Índigo';

  @override
  String get cellColorGrey => 'Gris';

  @override
  String cellColorPick(String color) {
    return 'Color: $color';
  }

  @override
  String get colTypeStatus => 'Estado';

  @override
  String get colTypePeople => 'Personas';

  @override
  String get colTypeDate => 'Fecha';

  @override
  String get colTypeTimeline => 'Cronograma';

  @override
  String get colTypeText => 'Texto';

  @override
  String get colTypeLongText => 'Texto largo';

  @override
  String get colTypeNumber => 'Número';

  @override
  String get colTypeCheckbox => 'Casilla';

  @override
  String get colTypeDropdown => 'Desplegable';

  @override
  String get colTypeTags => 'Etiquetas';

  @override
  String get colTypeLink => 'Enlace';

  @override
  String get colTypeEmail => 'Correo electrónico';

  @override
  String get colTypePhone => 'Teléfono';

  @override
  String get colTypeLocation => 'Ubicación';

  @override
  String get colTypeFiles => 'Archivos';

  @override
  String get colTypeRating => 'Valoración';

  @override
  String get colTypeVote => 'Voto';

  @override
  String colTypeItemId(String item, String itemCap) {
    return 'ID del $item';
  }

  @override
  String get colTypeCreationLog => 'Registro de creación';

  @override
  String get colTypeLastUpdated => 'Última actualización';

  @override
  String get colTypeAutoNumber => 'Numeración automática';

  @override
  String colTypeSectionBoardInfo(String board, String boardCap) {
    return 'Información del $board';
  }

  @override
  String get colTypeReadOnlyHint => 'Solo lectura, se rellena automáticamente';

  @override
  String get colTypePickerTitle => 'Añadir una columna';

  @override
  String colTypePickerTitleSubitem(String subitem, String subitemCap) {
    return 'Añadir una columna de $subitem';
  }

  @override
  String get colTypeColumnName => 'Nombre de la columna';

  @override
  String get columnsSheetTitle => 'Columnas';

  @override
  String get columnsSheetAddColumn => 'Añadir columna';

  @override
  String columnsSheetAddSubitemColumn(String subitem, String subitemCap) {
    return 'Añadir columna de $subitem';
  }

  @override
  String columnsSheetItemColumns(String item, String itemCap) {
    return 'Columnas de $item';
  }

  @override
  String columnsSheetSubitemColumns(String subitem, String subitemCap) {
    return 'Columnas de $subitem';
  }

  @override
  String columnsSheetHintEditable(String board, String boardCap) {
    return 'Arrastra para reordenar el $board. El ojo solo cambia esta vista.';
  }

  @override
  String get columnsSheetHintReadOnly => 'El ojo solo cambia esta vista.';

  @override
  String columnsSheetEmptySubitems(String subitem, String subitemCap) {
    return 'Aún no hay columnas de $subitem; aparecen con el primer $subitem.';
  }

  @override
  String get columnsSheetEmpty => 'Aún no hay columnas.';

  @override
  String get columnsSheetShowInView => 'Mostrar en esta vista';

  @override
  String get columnsSheetHideInView => 'Ocultar en esta vista';

  @override
  String get columnsSheetRenameColumn => 'Renombrar columna';

  @override
  String get columnsSheetSettings => 'Configuración';

  @override
  String columnsSheetDeleteTitle(String name) {
    return '¿Eliminar «$name»?';
  }

  @override
  String columnsSheetDeleteBodyItems(
    String item,
    String itemCap,
    String board,
    String boardCap,
  ) {
    return 'Sus valores se eliminarán de cada $item de este $board.';
  }

  @override
  String columnsSheetDeleteBodySubitems(
    String subitem,
    String subitemCap,
    String board,
    String boardCap,
  ) {
    return 'Sus valores se eliminarán de cada $subitem de este $board.';
  }

  @override
  String get colSettingsNewLabel => 'Nueva etiqueta';

  @override
  String get colSettingsNewOption => 'Nueva opción';

  @override
  String get colSettingsNameHint => 'Nombre';

  @override
  String colSettingsDescriptionTooLong(int max) {
    return 'La descripción debe tener menos de $max caracteres';
  }

  @override
  String colSettingsUnitTooLong(int max) {
    return 'La unidad debe tener menos de $max caracteres';
  }

  @override
  String get colSettingsKeepOne => 'Deja al menos una entrada';

  @override
  String colSettingsTitle(String column) {
    return 'Configuración de $column';
  }

  @override
  String get colSettingsSection => 'Configuración';

  @override
  String get colSettingsDescription => 'Descripción';

  @override
  String get colSettingsDescriptionHint => '¿Qué va en esta columna?';

  @override
  String get colSettingsLabels => 'Etiquetas';

  @override
  String get colSettingsOptions => 'Opciones';

  @override
  String colSettingsDoneHint(String items, String itemsCap) {
    return 'Los $items con una etiqueta de \"hecho\" cuentan como completados.';
  }

  @override
  String get colSettingsAddLabel => 'Añadir etiqueta';

  @override
  String get colSettingsAddOption => 'Añadir opción';

  @override
  String get colSettingsUnit => 'Unidad';

  @override
  String get colSettingsPrefix => 'Prefijo';

  @override
  String get colSettingsSuffix => 'Sufijo';

  @override
  String get colSettingsDecimals => 'Decimales';

  @override
  String get colSettingsAuto => 'Automático';

  @override
  String get colSettingsSummary => 'Resumen';

  @override
  String get colSettingsSummarySum => 'Suma';

  @override
  String get colSettingsSummaryAvg => 'Promedio';

  @override
  String get colSettingsSummaryMin => 'Mínimo';

  @override
  String get colSettingsSummaryMax => 'Máximo';

  @override
  String get colSettingsSummaryCount => 'Recuento';

  @override
  String get colSettingsMaxStars => 'Máximo de estrellas';

  @override
  String get colSettingsShowFooterSummary => 'Mostrar resumen en el pie';

  @override
  String colSettingsFooterHintStatus(String group, String groupCap) {
    return 'Distribución de etiquetas en cada $group';
  }

  @override
  String get colSettingsFooterHintCheckbox =>
      'Marcados sobre el total, p. ej., 3/8';

  @override
  String get colSettingsFooterHintPeople =>
      'Número de personas asignadas distintas';

  @override
  String get colSettingsFooterHintDate =>
      'De la fecha más temprana a la más tardía';

  @override
  String get colSettingsFooterHintTimeline =>
      'Del inicio más temprano al fin más tardío';

  @override
  String get colSettingsCountsAsDone => 'Cuenta como hecho';

  @override
  String get ruleFieldName => 'Nombre';

  @override
  String ruleFieldGroup(String group, String groupCap) {
    return '$groupCap';
  }

  @override
  String get ruleFieldDeleted => 'Columna eliminada';

  @override
  String get ruleClearAll => 'Borrar todo';

  @override
  String get filterOpContains => 'contiene';

  @override
  String get filterOpNotContains => 'no contiene';

  @override
  String get filterOpIs => 'es';

  @override
  String get filterOpIsNot => 'no es';

  @override
  String get filterOpIsAnyOf => 'es alguno de';

  @override
  String get filterOpIsNoneOf => 'no es ninguno de';

  @override
  String get filterOpIsEmpty => 'está vacío';

  @override
  String get filterOpIsNotEmpty => 'no está vacío';

  @override
  String get filterOpIsBefore => 'es anterior a';

  @override
  String get filterOpIsAfter => 'es posterior a';

  @override
  String get filterOpIsBetween => 'está entre';

  @override
  String get filterOpIsChecked => 'está marcado';

  @override
  String get filterOpIsNotChecked => 'no está marcado';

  @override
  String get datePresetToday => 'Hoy';

  @override
  String get datePresetYesterday => 'Ayer';

  @override
  String get datePresetTomorrow => 'Mañana';

  @override
  String get datePresetThisWeek => 'Esta semana';

  @override
  String get datePresetLastWeek => 'La semana pasada';

  @override
  String get datePresetNextWeek => 'La próxima semana';

  @override
  String get datePresetThisMonth => 'Este mes';

  @override
  String get datePresetLastMonth => 'El mes pasado';

  @override
  String get datePresetNextMonth => 'El próximo mes';

  @override
  String get datePresetPast => 'En el pasado';

  @override
  String get datePresetFuture => 'En el futuro';

  @override
  String get filterSheetValuePlaceholder => 'valor';

  @override
  String get filterSheetMe => 'Yo';

  @override
  String get filterSheetTitle => 'Filtros';

  @override
  String filterSheetMatchLabel(String items, String itemsCap) {
    return 'Mostrar $items que cumplan';
  }

  @override
  String get filterSheetMatchAll => 'Todas';

  @override
  String get filterSheetMatchAny => 'Alguna';

  @override
  String get filterSheetEmpty =>
      'Aún no hay filtros. Añade uno para acotar lo que muestra esta vista.';

  @override
  String get filterSheetWhere => 'Donde';

  @override
  String get filterSheetAnd => 'Y';

  @override
  String get filterSheetOr => 'O';

  @override
  String get filterSheetAddFilter => 'Añadir filtro';

  @override
  String get filterSheetAddAnother => 'Añadir otro filtro';

  @override
  String get filterSheetField => 'Campo';

  @override
  String get filterSheetCondition => 'Condición';

  @override
  String get filterSheetValue => 'Valor';

  @override
  String filterSheetGroups(String groups, String groupsCap) {
    return '$groupsCap';
  }

  @override
  String get filterSheetNothingToChoose => 'Todavía no hay nada para elegir.';

  @override
  String get filterSheetDate => 'Fecha';

  @override
  String get filterSheetPickSpecificDay => 'Elegir un día concreto';

  @override
  String get filterSheetBetween => 'Entre';

  @override
  String get filterSheetFrom => 'Desde';

  @override
  String get filterSheetTo => 'Hasta';

  @override
  String get filterSheetEndBeforeStart =>
      'El final no puede ser anterior al inicio.';

  @override
  String get sortSheetFieldCreated => 'Creado';

  @override
  String get sortSheetFieldUpdated => 'Actualizado';

  @override
  String get sortSheetSortBy => 'Ordenar por';

  @override
  String get sortSheetTitle => 'Ordenar';

  @override
  String sortSheetTieHint(String items, String itemsCap) {
    return 'Los $items se ordenan por la primera regla y los empates, por la siguiente.';
  }

  @override
  String sortSheetEmpty(
    String items,
    String itemsCap,
    String board,
    String boardCap,
  ) {
    return 'Los $items siguen el orden del $board. Añade una regla para ordenarlos.';
  }

  @override
  String get sortSheetDesc => 'Desc.';

  @override
  String get sortSheetAsc => 'Asc.';

  @override
  String get sortSheetAddSort => 'Añadir orden';

  @override
  String get sortSheetAddAnother => 'Añadir otro';

  @override
  String get condColorsColor => 'Color';

  @override
  String get condColorsTitle => 'Colores condicionales';

  @override
  String condColorsHint(String item, String itemCap) {
    return 'Gana la primera regla que coincida. Las reglas de fila tiñen todo el $item.';
  }

  @override
  String get condColorsEmpty =>
      'Aún no hay reglas de color. Resalta celdas o filas que cumplan una condición.';

  @override
  String get condColorsIf => 'Si';

  @override
  String get condColorsCell => 'Celda';

  @override
  String get condColorsRow => 'Fila';

  @override
  String get condColorsAddRule => 'Añadir regla';

  @override
  String get condColorsAddAnother => 'Añadir otra regla';

  @override
  String get summaryFooterAvg => 'prom.';

  @override
  String get summaryFooterMin => 'mín.';

  @override
  String get summaryFooterMax => 'máx.';

  @override
  String summaryFooterPeople(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count personas',
      one: '1 persona',
    );
    return '$_temp0';
  }

  @override
  String summaryFooterStatusCount(String label, int count) {
    return '$label: $count';
  }

  @override
  String summaryFooterNoStatus(int count) {
    return 'Sin estado: $count';
  }

  @override
  String summaryFooterDone(int done, int total) {
    return '$done/$total hechos';
  }

  @override
  String get shellCreate => 'Crear';

  @override
  String shellNewBoard(String board) {
    return 'Nuevo $board';
  }

  @override
  String get shellNewBoardSubtitle => 'Empieza desde cero o usa una plantilla';

  @override
  String shellSearchSubtitle(String boards, String items) {
    return 'Busca $boards y $items por nombre';
  }

  @override
  String get shellSearchHint => 'Buscar en todo';

  @override
  String get shellProfileTooltip => 'Perfil y configuración';

  @override
  String get shellSidebarCollapse => 'Contraer barra lateral';

  @override
  String get shellSidebarExpand => 'Expandir barra lateral';

  @override
  String shellNoBoards(String boards) {
    return 'Aún no hay $boards';
  }

  @override
  String get shellNavigation => 'Navegación principal';

  @override
  String get shortcutsTitle => 'Atajos de teclado';

  @override
  String get shortcutsSectionGeneral => 'General';

  @override
  String shortcutsSectionTable(String board, String boardCap) {
    return 'Tabla del $board';
  }

  @override
  String get shortcutsSearch => 'Buscar';

  @override
  String get shortcutsClose => 'Cerrar un panel o diálogo';

  @override
  String get shortcutsHelp => 'Mostrar atajos de teclado';

  @override
  String get shortcutsMoveCell => 'Moverse entre celdas';

  @override
  String get shortcutsEditCell => 'Editar la celda seleccionada';

  @override
  String shortcutsOpenItem(String item, String itemCap) {
    return 'Abrir el $item seleccionado';
  }

  @override
  String shortcutsAddBelow(String item, String itemCap) {
    return 'Añadir un $item debajo';
  }

  @override
  String get appMisconfiguredTitle => 'Esta compilación está mal configurada';

  @override
  String get appMisconfiguredBody =>
      'Se compiló sin una dirección de API. Vuelve a compilar con\n--dart-define=API_BASE_URL=https://…';

  @override
  String boardScreenTitleFallback(String board, String boardCap) {
    return '$boardCap';
  }

  @override
  String get boardScreenCancelSelection => 'Cancelar selección';

  @override
  String boardScreenSelectedCount(int count) {
    return '$count seleccionados';
  }

  @override
  String boardScreenSubtitle(
    String context,
    int count,
    String item,
    String items,
  ) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count $items',
      one: '1 $item',
    );
    return '$context · $_temp0';
  }

  @override
  String get boardScreenAddFavorite => 'Añadir a favoritos';

  @override
  String get boardScreenRemoveFavorite => 'Quitar de favoritos';

  @override
  String get boardScreenViews => 'Vistas';

  @override
  String boardScreenOptions(String board, String boardCap) {
    return 'Opciones del $board';
  }

  @override
  String boardScreenLiveSyncOffline(int seconds) {
    return 'Sincronización en vivo no disponible: se actualiza cada $seconds s';
  }

  @override
  String get boardScreenQuickFind => 'Búsqueda rápida';

  @override
  String get boardScreenClearQuickFind => 'Borrar búsqueda';

  @override
  String get boardScreenQuickFilters => 'Filtros rápidos';

  @override
  String get boardScreenFilters => 'Filtros';

  @override
  String get boardScreenSorted => 'Ordenado';

  @override
  String get boardScreenViewSaved => 'Vista guardada';

  @override
  String get boardScreenUnsaved => 'Cambios sin guardar';

  @override
  String get boardScreenSaveToView => 'Guardar en la vista';

  @override
  String get boardScreenDiscard => 'Descartar';

  @override
  String boardScreenArchiveItemsTitle(int count, String item, String items) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '¿Archivar $count $items?',
      one: '¿Archivar 1 $item?',
    );
    return '$_temp0';
  }

  @override
  String boardScreenArchiveItemsBody(
    String board,
    String boardCap,
    String items,
    String itemsCap,
  ) {
    return 'Desaparecen del $board y se pueden restaurar desde $itemsCap archivados.';
  }

  @override
  String boardScreenDeleteItemsTitle(int count, String item, String items) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '¿Eliminar $count $items?',
      one: '¿Eliminar 1 $item?',
    );
    return '$_temp0';
  }

  @override
  String get boardScreenTrashBody =>
      'Se mueven a la papelera y se eliminan definitivamente después de 30 días.';

  @override
  String boardScreenItemsUpdated(int count, String item, String items) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count $items actualizados',
      one: '1 $item actualizado',
    );
    return '$_temp0';
  }

  @override
  String boardMenuAddGroup(String group) {
    return 'Añadir $group';
  }

  @override
  String get boardMenuAddColumn => 'Añadir columna';

  @override
  String get boardMenuColumns => 'Columnas';

  @override
  String get boardMenuSort => 'Ordenar';

  @override
  String get boardMenuConditionalColors => 'Colores condicionales';

  @override
  String boardMenuSelectItems(String items, String itemsCap) {
    return 'Seleccionar $items';
  }

  @override
  String boardMenuMembers(String board, String boardCap) {
    return 'Miembros del $board';
  }

  @override
  String boardMenuDiscussion(String board, String boardCap) {
    return 'Conversación del $board';
  }

  @override
  String get boardMenuActivity => 'Registro de actividad';

  @override
  String boardMenuArchived(String items, String itemsCap) {
    return '$itemsCap archivados';
  }

  @override
  String boardMenuRename(String board, String boardCap) {
    return 'Renombrar $board';
  }

  @override
  String boardMenuChangeType(String board, String boardCap) {
    return 'Cambiar tipo de $board';
  }

  @override
  String boardMenuDuplicate(String board, String boardCap) {
    return 'Duplicar $board';
  }

  @override
  String get boardMenuSaveTemplate => 'Guardar como plantilla';

  @override
  String boardMenuInfo(String board, String boardCap) {
    return 'Información del $board';
  }

  @override
  String get boardMenuExport => 'Exportar a CSV';

  @override
  String boardMenuArchive(String board, String boardCap) {
    return 'Archivar $board';
  }

  @override
  String boardMenuDelete(String board, String boardCap) {
    return 'Eliminar $board';
  }

  @override
  String boardScreenInfoLine(String workspace, String type) {
    return '$workspace · $type';
  }

  @override
  String boardScreenGroupCount(int count, String group, String groups) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count $groups',
      one: '1 $group',
    );
    return '$_temp0';
  }

  @override
  String boardScreenItemCount(int count, String item, String items) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count $items',
      one: '1 $item',
    );
    return '$_temp0';
  }

  @override
  String boardScreenColumnCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count columnas',
      one: '1 columna',
    );
    return '$_temp0';
  }

  @override
  String boardScreenSubitemColumnCount(int count, String subitem) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count columnas de $subitem',
      one: '1 columna de $subitem',
    );
    return '$_temp0';
  }

  @override
  String boardScreenViewCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count vistas',
      one: '1 vista',
    );
    return '$_temp0';
  }

  @override
  String boardScreenCsvCopied(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'CSV copiado al portapapeles ($count filas)',
      one: 'CSV copiado al portapapeles (1 fila)',
    );
    return '$_temp0';
  }

  @override
  String boardScreenArchiveNamed(String name) {
    return '¿Archivar «$name»?';
  }

  @override
  String boardScreenDeleteNamed(String name) {
    return '¿Eliminar «$name»?';
  }

  @override
  String boardScreenArchiveBoardBody(String board, String boardCap) {
    return 'El $board desaparece de las listas. Sus datos se conservan y se puede restaurar en cualquier momento.';
  }

  @override
  String boardScreenDeleteBoardBody(
    int count,
    String board,
    String item,
    String items,
  ) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          'El $board y sus $count $items se mueven a la papelera y se eliminan definitivamente después de 30 días.',
      one:
          'El $board y su $item se mueven a la papelera y se eliminan definitivamente después de 30 días.',
      zero:
          'El $board se mueve a la papelera y se elimina definitivamente después de 30 días.',
    );
    return '$_temp0';
  }

  @override
  String boardScreenBoardType(String board, String boardCap) {
    return 'Tipo de $board';
  }

  @override
  String boardScreenNowMain(String board, String boardCap) {
    return 'El $board ahora es visible para todos en la cuenta';
  }

  @override
  String boardScreenNowPrivate(String board, String boardCap) {
    return 'El $board ahora es privado: solo para miembros';
  }

  @override
  String boardScreenNowShareable(String board, String boardCap) {
    return 'El $board ahora se puede compartir: solo para miembros';
  }

  @override
  String boardScreenNewGroup(String group) {
    return 'Nuevo $group';
  }

  @override
  String boardScreenGroupName(String group, String groupCap) {
    return 'Nombre del $group';
  }

  @override
  String get boardScreenWhichStatus => '¿Qué columna de estado?';

  @override
  String boardScreenExpandGroup(String group, String groupCap) {
    return 'Expandir $group';
  }

  @override
  String boardScreenCollapseGroup(String group, String groupCap) {
    return 'Contraer $group';
  }

  @override
  String boardScreenRenameGroup(String group, String groupCap) {
    return 'Renombrar $group';
  }

  @override
  String boardScreenGroupOptions(String group, String groupCap) {
    return 'Opciones del $group';
  }

  @override
  String get boardScreenChangeColor => 'Cambiar color';

  @override
  String boardScreenDeleteGroup(String group, String groupCap) {
    return 'Eliminar $group';
  }

  @override
  String boardScreenDeleteGroupEmpty(String group, String groupCap) {
    return 'Se eliminará el $group.';
  }

  @override
  String boardScreenDeleteGroupBody(
    int count,
    String group,
    String item,
    String items,
  ) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Esto elimina el $group y sus $count $items.',
      one: 'Esto elimina el $group y su $item.',
    );
    return '$_temp0';
  }

  @override
  String boardScreenGroupFiltered(int visible, int total) {
    return '$visible de $total';
  }

  @override
  String boardScreenGroupColor(String group, String groupCap) {
    return 'Color del $group';
  }

  @override
  String boardScreenUpdatesCount(int count, String update, String updates) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count $updates',
      one: '1 $update',
    );
    return '$_temp0';
  }

  @override
  String boardScreenNewSubitem(String subitem, String subitemCap) {
    return 'Nuevo $subitem';
  }

  @override
  String boardScreenSubitemName(String subitem, String subitemCap) {
    return 'Nombre del $subitem';
  }

  @override
  String boardScreenNewItem(String item) {
    return 'Nuevo $item';
  }

  @override
  String boardScreenOpenItem(String item, String itemCap) {
    return 'Abrir $item';
  }

  @override
  String boardScreenItemOptions(String item, String itemCap) {
    return 'Opciones del $item';
  }

  @override
  String boardScreenRenameItem(String item, String itemCap) {
    return 'Renombrar $item';
  }

  @override
  String boardScreenRenameSubitem(String subitem, String subitemCap) {
    return 'Renombrar $subitem';
  }

  @override
  String boardScreenAddSubitem(String subitem, String subitemCap) {
    return 'Añadir $subitem';
  }

  @override
  String boardScreenMoveToGroup(String group, String groupCap) {
    return 'Mover a $group';
  }

  @override
  String boardScreenMoveToBoard(String board, String boardCap) {
    return 'Mover a $board';
  }

  @override
  String boardScreenArchiveSubtitle(String board, String boardCap) {
    return 'Se oculta del $board y se puede restaurar en cualquier momento';
  }

  @override
  String boardScreenDeleteItemBody(int count, String subitem, String subitems) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          'Se mueve a la papelera y se elimina definitivamente después de 30 días. Sus $count $subitems también.',
      one:
          'Se mueve a la papelera y se elimina definitivamente después de 30 días. Su $subitem también.',
      zero:
          'Se mueve a la papelera y se elimina definitivamente después de 30 días.',
    );
    return '$_temp0';
  }

  @override
  String boardScreenNoOtherGroup(String group, String groupCap) {
    return 'No hay otro $group al que mover';
  }

  @override
  String get boardScreenMoveTo => 'Mover a';

  @override
  String boardScreenAddItem(String item) {
    return 'Añadir $item';
  }

  @override
  String boardScreenItemName(String item, String itemCap) {
    return 'Nombre del $item';
  }

  @override
  String gridItemColumn(String item, String itemCap) {
    return '$itemCap';
  }

  @override
  String gridResizeColumn(String column) {
    return 'Cambiar tamaño de $column';
  }

  @override
  String gridSelectRow(String name) {
    return 'Seleccionar $name';
  }

  @override
  String gridLabel(
    int rows,
    String board,
    String boardCap,
    String item,
    String items,
  ) {
    String _temp0 = intl.Intl.pluralLogic(
      rows,
      locale: localeName,
      other: '$rows $items',
      one: '1 $item',
    );
    return 'Tabla del $board, $_temp0';
  }

  @override
  String itemUpdateTimeEdited(String time) {
    return '$time · editado';
  }

  @override
  String get itemUpdateBookmark => 'Guardar';

  @override
  String get itemUpdateRemoveBookmark => 'Quitar de guardados';

  @override
  String itemUpdateActions(String update, String updateCap) {
    return 'Acciones de la $update';
  }

  @override
  String itemUpdateEditTitle(String update, String updateCap) {
    return 'Editar $update';
  }

  @override
  String itemUpdateEditHint(String update, String updateCap) {
    return 'Edita tu $update…';
  }

  @override
  String itemUpdateDeleteTitle(String update, String updateCap) {
    return '¿Eliminar esta $update?';
  }

  @override
  String itemUpdateDeleteBody(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'También se eliminarán sus $count respuestas.',
      one: 'También se eliminará su respuesta.',
      zero: 'Esta acción no se puede deshacer.',
    );
    return '$_temp0';
  }

  @override
  String get itemUpdateLinkCopied => 'Enlace copiado';

  @override
  String get itemUpdateReact => 'Reaccionar';

  @override
  String get itemUpdateAddReaction => 'Añadir reacción';

  @override
  String get itemUpdateReply => 'Responder';

  @override
  String itemComposerReplyingTo(String name) {
    return 'Respondiendo a $name';
  }

  @override
  String get itemComposerCancelReply => 'Cancelar respuesta';

  @override
  String get itemComposerAttach => 'Adjuntar un archivo';

  @override
  String get itemComposerBold => 'Negrita';

  @override
  String get itemComposerItalic => 'Cursiva';

  @override
  String get itemComposerStrikethrough => 'Tachado';

  @override
  String get itemComposerCode => 'Código';

  @override
  String get itemComposerLink => 'Enlace';

  @override
  String get itemComposerBulletList => 'Lista con viñetas';

  @override
  String get itemComposerNumberedList => 'Lista numerada';

  @override
  String itemComposerMentionEveryone(String board, String boardCap) {
    return 'Todos en este $board';
  }

  @override
  String itemComposerMentionEveryoneHint(String board, String boardCap) {
    return 'Notifica a todos los miembros de este $board';
  }

  @override
  String get homeSwitchAccount => 'Cambiar de cuenta';

  @override
  String get homeGoodMorning => 'Buenos días,';

  @override
  String get homeGoodAfternoon => 'Buenas tardes,';

  @override
  String get homeGoodEvening => 'Buenas noches,';

  @override
  String get homeYourAccounts => 'Tus cuentas';

  @override
  String get homeSetupTitle => 'Termina la configuración';

  @override
  String get homeSetupSubtitle =>
      'Unos pasos para sacar el máximo partido a Dayflow';

  @override
  String homeSetupCreateFirstBoard(String board) {
    return 'Crea tu primer $board';
  }

  @override
  String get homeSetupCreateFirstBoardHint =>
      'Todo gran proyecto empieza con un plan';

  @override
  String get homeSetupGetStartedBasics => 'Empieza con lo básico';

  @override
  String get homeSetupGetStartedBasicsHint =>
      'Aprende a crear un flujo de trabajo';

  @override
  String get homeSetupUnlockFullExperience =>
      'Desbloquea la experiencia completa';

  @override
  String get homeSetupUnlockFullExperienceHint =>
      'Prueba Dayflow en tu ordenador';

  @override
  String homeFavoritesEmptyTitle(String boards) {
    return 'Marca con estrella los $boards que más usas';
  }

  @override
  String get homeFavoritesEmptyBody =>
      'Aparecerán aquí para acceder rápidamente';

  @override
  String get homeRecentlyVisited => 'Visitados recientemente';

  @override
  String get homeAddToFavorites => 'Añadir a favoritos';

  @override
  String get homeRemoveFromFavorites => 'Quitar de favoritos';

  @override
  String myWorkHideDone(String items, String itemsCap) {
    return 'Ocultar $items terminados';
  }

  @override
  String myWorkShowingDone(String items, String itemsCap) {
    return 'Mostrando $items terminados';
  }

  @override
  String myWorkBoards(String boards, String boardsCap) {
    return '$boardsCap';
  }

  @override
  String myWorkBoardsFiltered(String boards, String boardsCap) {
    return '$boardsCap (filtrados)';
  }

  @override
  String get myWorkOverdue => 'Vencidos';

  @override
  String get myWorkToday => 'Hoy';

  @override
  String get myWorkThisWeek => 'Esta semana';

  @override
  String get myWorkLater => 'Más adelante';

  @override
  String get myWorkNoDate => 'Sin fecha';

  @override
  String get myWorkDone => 'Terminados';

  @override
  String myWorkVisibleBoards(String boards, String boardsCap) {
    return '$boardsCap visibles';
  }

  @override
  String myWorkEmptyFilteredTitle(String boards, String boardsCap) {
    return 'No hay nada en los $boards visibles';
  }

  @override
  String myWorkEmptyFilteredBody(String boards, String boardsCap) {
    return 'Ajusta el filtro de $boards para ver más.';
  }

  @override
  String myWorkEmptyTitle(String items, String itemsCap) {
    return '¡Bien hecho!\nNo tienes $items aquí.';
  }

  @override
  String myWorkEmptyBody(
    String items,
    String itemsCap,
    String boards,
    String boardsCap,
  ) {
    return 'Para que aparezcan $items en Mi trabajo, necesitas una columna\nde Personas en los $boards correspondientes.';
  }

  @override
  String myWorkEmptyCompletedBody(
    int count,
    String item,
    String items,
    String boards,
  ) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          'Has completado $count $items.\nPara que aparezcan $items aquí, necesitas una columna\nde Personas en los $boards correspondientes.',
      one:
          'Has completado 1 $item.\nPara que aparezcan $items aquí, necesitas una columna\nde Personas en los $boards correspondientes.',
    );
    return '$_temp0';
  }

  @override
  String notificationsAssigned(String actor, String item) {
    return '$actor te asignó a \"$item\"';
  }

  @override
  String notificationsMentioned(String actor, String item) {
    return '$actor te mencionó en \"$item\"';
  }

  @override
  String notificationsReplied(String actor, String update, String updateCap) {
    return '$actor respondió a tu $update';
  }

  @override
  String notificationsNewUpdate(String item, String update, String updateCap) {
    return 'Nueva $update en \"$item\"';
  }

  @override
  String notificationsBoardInvite(String actor, String board) {
    return '$actor te invitó a \"$board\"';
  }

  @override
  String notificationsAccountInvite(String actor) {
    return '$actor te invitó a su cuenta';
  }

  @override
  String get notificationsFilterAll => 'Todas';

  @override
  String get notificationsFilterUnread => 'No leídas';

  @override
  String get notificationsFilterMentioned => 'Me mencionaron';

  @override
  String get notificationsFilterAssigned => 'Asignadas a mí';

  @override
  String get notificationsSearchHint => 'Buscar notificaciones';

  @override
  String get notificationsStopSearching => 'Dejar de buscar';

  @override
  String get notificationsMarkAllRead => 'Marcar todo como leído';

  @override
  String get notificationsEmptyFilteredTitle => 'No hay coincidencias';

  @override
  String get notificationsEmptyTitle =>
      '¡Preparados, listos, a recibir notificaciones!';

  @override
  String get notificationsEmptyFilteredBody =>
      'Prueba con otro filtro u otro término de búsqueda.';

  @override
  String get notificationsEmptyBody =>
      'Aquí recibirás una notificación cada vez\nque pase algo importante.';

  @override
  String searchHint(
    String boards,
    String boardsCap,
    String items,
    String itemsCap,
  ) {
    return 'Buscar $boards y $items';
  }

  @override
  String get searchMinChars => 'Escribe al menos dos caracteres';

  @override
  String searchNoMatches(String query) {
    return 'No hay resultados para \"$query\"';
  }

  @override
  String searchBoards(String boards, String boardsCap) {
    return '$boardsCap';
  }

  @override
  String searchItems(String items, String itemsCap) {
    return '$itemsCap';
  }

  @override
  String feedTitle(String update, String updateCap) {
    return 'Feed de $update';
  }

  @override
  String feedTitleWithCount(int count, String update, String updateCap) {
    return 'Feed de $update ($count)';
  }

  @override
  String get feedShowEverything => 'Mostrar todo';

  @override
  String get feedBookmarksOnly => 'Solo guardados';

  @override
  String feedFilterByBoard(String board, String boardCap) {
    return 'Filtrar por $board';
  }

  @override
  String get feedNoBookmarks => 'Aún no hay guardados';

  @override
  String feedNoUpdates(String updates, String updatesCap) {
    return 'Aún no hay $updates';
  }

  @override
  String feedNoBookmarksBody(String update, String updateCap) {
    return 'Guarda una $update para encontrarla aquí más tarde.';
  }

  @override
  String feedNoUpdatesBody(
    String updates,
    String updatesCap,
    String board,
    String boardCap,
  ) {
    return 'Aquí llegan las $updates de cada $board.';
  }

  @override
  String feedAllBoards(String boards, String boardsCap) {
    return 'Todos los $boards';
  }

  @override
  String get membersTitle => 'Miembros';

  @override
  String get membersInvite => 'Invitar';

  @override
  String membersCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count miembros',
      one: '1 miembro',
    );
    return '$_temp0';
  }

  @override
  String membersActiveDeactivated(int active, int deactivated) {
    return 'Activos: $active · Desactivados: $deactivated';
  }

  @override
  String get membersPendingInvitations => 'Invitaciones pendientes';

  @override
  String get membersInviteTeammates => 'Invitar a compañeros';

  @override
  String membersInvitationSent(String email) {
    return 'Invitación enviada a $email';
  }

  @override
  String get membersInviteTitle => 'Invitar a un compañero';

  @override
  String get membersEmailLabel => 'Correo electrónico';

  @override
  String get membersSendInvitation => 'Enviar invitación';

  @override
  String get membersChangeRole => 'Cambiar rol';

  @override
  String get membersYouSuffix => '(tú)';

  @override
  String get membersDeactivatedBadge => 'Desactivado';

  @override
  String get membersOptions => 'Opciones del miembro';

  @override
  String get membersReactivate => 'Reactivar';

  @override
  String get membersDeactivate => 'Desactivar';

  @override
  String get membersRemoveFromAccount => 'Quitar de la cuenta';

  @override
  String membersRoleChanged(String name, String role) {
    return '$name ahora es $role';
  }

  @override
  String membersDeactivateTitle(String name) {
    return '¿Desactivar a $name?';
  }

  @override
  String membersDeactivateBody(
    String items,
    String itemsCap,
    String updates,
    String updatesCap,
  ) {
    return 'No podrá iniciar sesión en esta cuenta hasta que se reactive. Sus $items y $updates se conservan.';
  }

  @override
  String membersDeactivated(String name) {
    return '$name desactivado';
  }

  @override
  String membersReactivated(String name) {
    return '$name reactivado';
  }

  @override
  String membersRemoveTitle(String name) {
    return '¿Quitar a $name?';
  }

  @override
  String membersRemoveBody(
    String items,
    String itemsCap,
    String updates,
    String updatesCap,
  ) {
    return 'Perderá el acceso a esta cuenta. Sus $items y $updates se conservan.';
  }

  @override
  String membersRemoved(String name) {
    return '$name eliminado de la cuenta';
  }

  @override
  String membersInvitedAs(String role) {
    return 'Invitado como $role · pendiente';
  }

  @override
  String get membersCopyInviteLink => 'Copiar enlace de invitación';

  @override
  String get membersInviteLinkCopied => 'Enlace de invitación copiado';

  @override
  String get membersRevoke => 'Revocar';

  @override
  String get membersRoleAdmin => 'Administrador';

  @override
  String get membersRoleMember => 'Miembro';

  @override
  String get membersRoleViewer => 'Lector';

  @override
  String get membersRoleGuest => 'Invitado';

  @override
  String get membersRoleAdminBlurb => 'Acceso total, puede gestionar miembros';

  @override
  String membersRoleMemberBlurb(String boards, String boardsCap) {
    return 'Puede crear y editar $boards';
  }

  @override
  String get membersRoleViewerBlurb => 'Acceso de solo lectura';

  @override
  String membersRoleGuestBlurb(String boards, String boardsCap) {
    return 'Solo ve los $boards compartibles a los que se le añade';
  }

  @override
  String get archiveTitle => 'Archivo y papelera';

  @override
  String get archiveTabArchive => 'Archivo';

  @override
  String get archiveTabTrash => 'Papelera';

  @override
  String archiveDeleteTitle(String name) {
    return '¿Eliminar \"$name\" de forma permanente?';
  }

  @override
  String get archiveDeleteBody => 'Esta acción no se puede deshacer.';

  @override
  String get archiveDeletePermanently => 'Eliminar permanentemente';

  @override
  String archiveRestored(String name) {
    return 'Se restauró \"$name\"';
  }

  @override
  String archiveDeleted(String name) {
    return 'Se eliminó \"$name\" de forma permanente';
  }

  @override
  String archiveBoards(String boards, String boardsCap) {
    return '$boardsCap';
  }

  @override
  String archiveItems(String items, String itemsCap) {
    return '$itemsCap';
  }

  @override
  String get archiveStampArchived => 'Archivado';

  @override
  String get archiveStampDeleted => 'Eliminado';

  @override
  String get archiveStampArchivedJustNow => 'Archivado hace un momento';

  @override
  String get archiveStampDeletedJustNow => 'Eliminado hace un momento';

  @override
  String archiveStampArchivedAgo(String time) {
    return 'Archivado hace $time';
  }

  @override
  String archiveStampDeletedAgo(String time) {
    return 'Eliminado hace $time';
  }

  @override
  String get archiveStampArchivedYesterday => 'Archivado ayer';

  @override
  String get archiveStampDeletedYesterday => 'Eliminado ayer';

  @override
  String archiveStampArchivedOn(String date) {
    return 'Archivado el $date';
  }

  @override
  String archiveStampDeletedOn(String date) {
    return 'Eliminado el $date';
  }

  @override
  String get archivePurgedSoon => 'se eliminará pronto';

  @override
  String archivePurgedIn(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'se eliminará en $count días',
      one: 'se eliminará en 1 día',
    );
    return '$_temp0';
  }

  @override
  String archivePrivateBoard(String board, String boardCap) {
    return '$boardCap privado';
  }

  @override
  String archiveShareableBoard(String board, String boardCap) {
    return '$boardCap compartible';
  }

  @override
  String archiveBoardMeta(
    String workspace,
    int count,
    String item,
    String items,
  ) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count $items',
      one: '1 $item',
    );
    return '$workspace · $_temp0';
  }

  @override
  String archiveInParent(String name) {
    return 'en $name';
  }

  @override
  String get archiveTrashEmptyTitle => 'La papelera está vacía';

  @override
  String get archiveEmptyTitle => 'No hay nada en el archivo';

  @override
  String archiveTrashEmptyBody(
    String boards,
    String boardsCap,
    String items,
    String itemsCap,
  ) {
    return 'Los $boards y $items eliminados se quedan aquí 30 días\nantes de borrarse definitivamente.';
  }

  @override
  String archiveEmptyBody(
    String boards,
    String boardsCap,
    String items,
    String itemsCap,
  ) {
    return 'Los $boards y $items archivados aparecen aquí,\nlistos para restaurarlos cuando los necesites.';
  }

  @override
  String get activityTitle => 'Actividad';

  @override
  String get activityGroupAll => 'Todo';

  @override
  String activityGroupItems(String items, String itemsCap) {
    return '$itemsCap';
  }

  @override
  String get activityGroupValues => 'Valores';

  @override
  String get activityGroupStructure => 'Estructura';

  @override
  String activityGroupBoard(String board, String boardCap) {
    return '$boardCap';
  }

  @override
  String get activityPerson => 'Persona';

  @override
  String get activityFilterByPerson => 'Filtrar por persona';

  @override
  String get activityAnyone => 'Cualquiera';

  @override
  String get activityUndoTitle => '¿Deshacer este cambio?';

  @override
  String activityUndoBody(String change) {
    return 'Esto revierte \"$change\". La acción de deshacer también queda registrada.';
  }

  @override
  String get activityUndo => 'Deshacer';

  @override
  String get activityChangeUndone => 'Cambio deshecho';

  @override
  String get activityUndoneTag => 'Deshecho';

  @override
  String get activityLoading => 'Cargando…';

  @override
  String get activityLoadMore => 'Cargar más';

  @override
  String get activityBeginningOfLog => 'Inicio del registro';

  @override
  String get activityEmptyFilteredTitle => 'Nada coincide con este filtro';

  @override
  String get activityEmptyTitle => 'Aún no hay actividad';

  @override
  String get activityEmptyFilteredBody =>
      'Prueba con otro grupo u otra persona.';

  @override
  String activityEmptyBody(String board, String boardCap) {
    return 'Todos los cambios de este $board se registran aquí,\ny los recientes se pueden deshacer.';
  }

  @override
  String get activityLoadOlder => 'Cargar actividad anterior';

  @override
  String get activityValueYes => 'Sí';

  @override
  String get activityValueNo => 'No';

  @override
  String get activityValueChecked => 'Marcado';

  @override
  String get activityValueUnchecked => 'Sin marcar';

  @override
  String activityValueCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count valores',
      one: '1 valor',
    );
    return '$_temp0';
  }

  @override
  String activityValuePeople(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count personas',
      one: '1 persona',
    );
    return '$_temp0';
  }

  @override
  String activityValueTags(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count etiquetas',
      one: '1 etiqueta',
    );
    return '$_temp0';
  }

  @override
  String activityValueFiles(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count archivos',
      one: '1 archivo',
    );
    return '$_temp0';
  }

  @override
  String activityItemCreated(String actor, String item, String itemCap) {
    return '$actor creó este $item';
  }

  @override
  String activitySubitemAdded(String actor, String subitem, String subitemCap) {
    return '$actor añadió un $subitem';
  }

  @override
  String activityItemRenamedTo(String actor, String name) {
    return '$actor le cambió el nombre a \"$name\"';
  }

  @override
  String activityItemMoved(String actor, String group, String groupCap) {
    return '$actor lo movió a otro $group';
  }

  @override
  String activityItemMovedToBoard(String actor, String board, String boardCap) {
    return '$actor lo movió a otro $board';
  }

  @override
  String activityItemDuplicated(String actor, String item, String itemCap) {
    return '$actor duplicó un $item';
  }

  @override
  String activityItemArchived(String actor) {
    return '$actor lo archivó';
  }

  @override
  String activityItemTrashed(String actor) {
    return '$actor lo eliminó';
  }

  @override
  String activityItemRestored(String actor) {
    return '$actor lo restauró';
  }

  @override
  String activityColumnValueChanged(String actor, String column) {
    return '$actor cambió $column';
  }

  @override
  String activityValueChanged(String actor) {
    return '$actor cambió el valor de una columna';
  }

  @override
  String activityBoardCreated(String actor, String board, String boardCap) {
    return '$actor creó el $board';
  }

  @override
  String activityBoardRenamed(
    String actor,
    String name,
    String board,
    String boardCap,
  ) {
    return '$actor cambió el nombre del $board a \"$name\"';
  }

  @override
  String activityBoardArchived(String actor, String board, String boardCap) {
    return '$actor archivó el $board';
  }

  @override
  String activityBoardTrashed(String actor, String board, String boardCap) {
    return '$actor eliminó el $board';
  }

  @override
  String activityBoardRestored(String actor, String board, String boardCap) {
    return '$actor restauró el $board';
  }

  @override
  String activityGroupCreated(String actor, String group, String groupCap) {
    return '$actor añadió un $group';
  }

  @override
  String activityGroupRenamed(
    String actor,
    String name,
    String group,
    String groupCap,
  ) {
    return '$actor cambió el nombre de un $group a \"$name\"';
  }

  @override
  String activityGroupDeleted(String actor, String group, String groupCap) {
    return '$actor eliminó un $group';
  }

  @override
  String activityColumnCreated(String actor, String name) {
    return '$actor añadió la columna \"$name\"';
  }

  @override
  String activityColumnRenamed(String actor, String name) {
    return '$actor cambió el nombre de una columna a \"$name\"';
  }

  @override
  String activityColumnMoved(String actor) {
    return '$actor reordenó las columnas';
  }

  @override
  String activityColumnDeleted(String actor, String name) {
    return '$actor eliminó la columna \"$name\"';
  }

  @override
  String activityMemberAdded(String actor) {
    return '$actor añadió un miembro';
  }

  @override
  String activityMemberRemoved(String actor) {
    return '$actor quitó a un miembro';
  }

  @override
  String activityUndone(String actor) {
    return '$actor deshizo un cambio';
  }

  @override
  String activityOther(String actor, String event) {
    return '$actor $event';
  }

  @override
  String activityFeedItemCreated(String actor, String item) {
    return '$actor creó \"$item\"';
  }

  @override
  String activityFeedSubitemAdded(
    String actor,
    String item,
    String subitem,
    String subitemCap,
  ) {
    return '$actor añadió el $subitem \"$item\"';
  }

  @override
  String activityFeedItemRenamed(String actor, String from, String to) {
    return '$actor cambió el nombre de \"$from\" a \"$to\"';
  }

  @override
  String activityFeedItemMoved(
    String actor,
    String item,
    String group,
    String groupCap,
  ) {
    return '$actor movió \"$item\" a otro $group';
  }

  @override
  String activityFeedItemArchived(String actor, String item) {
    return '$actor archivó \"$item\"';
  }

  @override
  String activityFeedItemTrashed(String actor, String item) {
    return '$actor eliminó \"$item\"';
  }

  @override
  String activityFeedItemRestored(String actor, String item) {
    return '$actor restauró \"$item\"';
  }

  @override
  String activityFeedItemDuplicated(String actor, String name) {
    return '$actor duplicó \"$name\"';
  }

  @override
  String activityFeedColumnValueChanged(
    String actor,
    String column,
    String item,
  ) {
    return '$actor cambió $column en \"$item\"';
  }

  @override
  String activityFeedValueChanged(String actor, String item) {
    return '$actor cambió un valor en \"$item\"';
  }

  @override
  String itemRenameTitle(String item, String itemCap) {
    return 'Cambiar nombre del $item';
  }

  @override
  String itemArchivedToast(String name) {
    return 'Se archivó \"$name\"';
  }

  @override
  String itemTrashedToast(String name) {
    return 'Se movió \"$name\" a la papelera';
  }

  @override
  String itemDeleteTitle(String name) {
    return '¿Eliminar \"$name\"?';
  }

  @override
  String itemDeleteBody(int count, String subitem, String subitems) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          'Se moverá a la papelera junto con sus $count $subitems y se eliminarán definitivamente después de 30 días, a menos que los restaures.',
      one:
          'Se moverá a la papelera junto con su $subitem y se eliminarán definitivamente después de 30 días, a menos que los restaures.',
      zero:
          'Se moverá a la papelera y se eliminará definitivamente después de 30 días, a menos que lo restaures.',
    );
    return '$_temp0';
  }

  @override
  String itemCreatedAgo(String time) {
    return 'creado $time';
  }

  @override
  String itemTitleFallback(String item, String itemCap) {
    return '$itemCap';
  }

  @override
  String itemOpenBoard(String board, String boardCap) {
    return 'Abrir $board';
  }

  @override
  String get itemTabColumns => 'Columnas';

  @override
  String itemTabUpdates(String updatesCap) {
    return '$updatesCap';
  }

  @override
  String itemTabUpdatesCount(int count, String updatesCap) {
    return '$updatesCap ($count)';
  }

  @override
  String get itemTabFiles => 'Archivos';

  @override
  String itemTabSubitemsCount(int count, String subitemsCap) {
    return '$subitemsCap ($count)';
  }

  @override
  String itemInParent(String name) {
    return 'en $name';
  }

  @override
  String itemParentFallback(String item, String itemCap) {
    return '$item principal';
  }

  @override
  String itemSetColumn(String column) {
    return 'Establecer $column';
  }

  @override
  String get itemActivityUndone => 'deshecho';

  @override
  String itemUpdatesEmptyTitle(
    String update,
    String updateCap,
    String item,
    String itemCap,
  ) {
    return 'Escribe la primera $update de este $item';
  }

  @override
  String get itemUpdatesEmptyBody =>
      'Menciona a alguien o sube archivos para compartirlos\ncon tu equipo';

  @override
  String itemWriteUpdateHint(String update, String updateCap) {
    return 'Escribe una $update… (@nombre para mencionar)';
  }

  @override
  String get itemWriteReplyHint => 'Escribe una respuesta…';

  @override
  String itemFilesEmptyTitle(String item, String itemCap) {
    return 'No hay archivos en este $item';
  }

  @override
  String itemFilesEmptyBody(String item, String itemCap) {
    return 'Sube archivos para tener todo lo de este\n$item en un solo lugar.';
  }

  @override
  String get itemUploadFile => 'Subir archivo';

  @override
  String get itemDeleteFile => 'Eliminar archivo';

  @override
  String itemSubitemsEmptyTitle(String subitems, String subitemsCap) {
    return 'Aún no hay $subitems';
  }

  @override
  String itemSubitemsEmptyBody(String item, String itemCap) {
    return 'Divide este $item en pasos más pequeños\nque puedas seguir uno a uno.';
  }

  @override
  String itemSubitemsEmptyReadOnly(String item, String itemCap) {
    return 'Este $item no se ha dividido en pasos.';
  }

  @override
  String itemSubitemActions(String subitem, String subitemCap) {
    return 'Acciones del $subitem';
  }

  @override
  String itemAddSubitem(String subitem, String subitemCap) {
    return 'Añadir $subitem';
  }

  @override
  String get itemSetShort => 'Establecer';

  @override
  String get termWorkspace => 'espacio de trabajo';

  @override
  String get termWorkspaces => 'espacios de trabajo';

  @override
  String get termBoard => 'tablero';

  @override
  String get termBoards => 'tableros';

  @override
  String get termGroup => 'grupo';

  @override
  String get termGroups => 'grupos';

  @override
  String get termItem => 'elemento';

  @override
  String get termItems => 'elementos';

  @override
  String get termSubitem => 'subelemento';

  @override
  String get termSubitems => 'subelementos';

  @override
  String get termUpdate => 'actualización';

  @override
  String get termUpdates => 'actualizaciones';

  @override
  String get orgSettingsTitle => 'Configuración de la organización';

  @override
  String get orgSettingsEntrySubtitle =>
      'Marca, terminología, región y funciones';

  @override
  String get orgReadOnly =>
      'Solo los administradores pueden cambiar esta configuración.';

  @override
  String get orgBranding => 'Marca';

  @override
  String get orgDisplayName => 'Nombre visible';

  @override
  String get orgLogo => 'Logotipo';

  @override
  String get orgLogoUpload => 'Subir logotipo';

  @override
  String get orgLogoRemove => 'Quitar logotipo';

  @override
  String get orgPrimaryColor => 'Color principal';

  @override
  String get orgAccentColor => 'Color de acento';

  @override
  String get orgColorHint => '#RRGGBB, vacío para el predeterminado';

  @override
  String get orgColorInvalid => 'Usa un color #RRGGBB';

  @override
  String orgContrastLow(String ratio, String min) {
    return 'Contraste $ratio:1 con texto blanco, se necesita $min:1';
  }

  @override
  String orgContrastOk(String ratio) {
    return 'Contraste $ratio:1 con texto blanco';
  }

  @override
  String get orgLoginMessage => 'Mensaje de la pantalla de inicio de sesión';

  @override
  String get orgTerminology => 'Terminología';

  @override
  String get orgTerminologyHint =>
      'Cambia el nombre de los sustantivos principales para toda la organización. Deja un campo vacío para usar el predeterminado.';

  @override
  String get orgTerminologyLanguage => 'Términos para';

  @override
  String get orgSingular => 'Singular';

  @override
  String get orgPlural => 'Plural';

  @override
  String get orgLocale => 'Idioma y región';

  @override
  String get orgDefaultLanguage => 'Idioma predeterminado';

  @override
  String get orgTimezone => 'Zona horaria';

  @override
  String get orgTimezoneHint => 'Nombre IANA, p. ej. Africa/Addis_Ababa';

  @override
  String get orgCalendar => 'Calendario';

  @override
  String get orgCalendarGregorian => 'Gregoriano';

  @override
  String get orgCalendarEthiopian => 'Etíope';

  @override
  String get orgCalendarBoth => 'Ambos';

  @override
  String get orgWeekStart => 'La semana empieza el';

  @override
  String get orgWeekMonday => 'Lunes';

  @override
  String get orgWeekSunday => 'Domingo';

  @override
  String get orgWeekSaturday => 'Sábado';

  @override
  String get orgDateFormat => 'Formato de fecha';

  @override
  String get orgNumberFormat => 'Formato numérico';

  @override
  String get orgFormatLocale => 'Según el idioma';

  @override
  String get orgCurrency => 'Moneda predeterminada';

  @override
  String get orgCurrencyHint => 'Código ISO 4217, p. ej. ETB';

  @override
  String get orgFeatures => 'Funciones';

  @override
  String get orgFeaturesHint =>
      'Los módulos desactivados se ocultan en la app y el servidor los rechaza.';

  @override
  String get orgFeatureAutomations => 'Automatizaciones';

  @override
  String get orgFeatureAgile => 'Ágil: sprints e informes';

  @override
  String get orgFeatureTimeTracking => 'Control de tiempo';

  @override
  String get orgFeatureFormulas => 'Fórmulas';

  @override
  String get orgFeaturePublicApi => 'API pública y tokens';

  @override
  String get orgFeatureWebhooks => 'Webhooks';

  @override
  String get orgFeatureImportExport => 'Importar y exportar';

  @override
  String get orgFeatureSso => 'Inicio de sesión único';

  @override
  String get orgSave => 'Guardar cambios';

  @override
  String get orgSaved => 'Configuración de la organización guardada';

  @override
  String get languageAmharic => 'አማርኛ (amárico)';

  @override
  String get settingsTimezone => 'Zona horaria';

  @override
  String get settingsCalendarDisplay => 'Calendario';

  @override
  String settingsFollowOrg(String value) {
    return 'Predeterminado de la organización ($value)';
  }

  @override
  String fileVersionBadge(int number) {
    return 'v$number';
  }

  @override
  String get fileVersionsTitle => 'Historial de versiones';

  @override
  String get fileVersionsOpen => 'Versiones';

  @override
  String get fileVersionUpload => 'Subir nueva versión';

  @override
  String get fileVersionChangeNote => 'Nota de cambios';

  @override
  String get fileVersionChangeNoteHint => '¿Qué cambió en esta versión?';

  @override
  String get fileVersionCurrent => 'Actual';

  @override
  String get fileVersionRestore => 'Restaurar';

  @override
  String fileVersionRestored(int number) {
    return 'Se restauró v$number como versión actual';
  }

  @override
  String fileVersionRestoredFrom(int number) {
    return 'Restaurada desde v$number';
  }

  @override
  String get fileVersionDelete => 'Eliminar versión';

  @override
  String fileVersionDeleteConfirm(int number) {
    return '¿Eliminar v$number? No se puede deshacer.';
  }

  @override
  String get fileVersionDownload => 'Copiar enlace de descarga';

  @override
  String get fileVersionEditNote => 'Editar nota';

  @override
  String fileVersionUploaded(int number) {
    return 'Se subió v$number';
  }

  @override
  String fileVersionMeta(String name, String date, String size) {
    return '$name · $date · $size';
  }

  @override
  String get fileLockCheckOut => 'Reservar';

  @override
  String get fileLockRelease => 'Liberar';

  @override
  String get fileLockBreak => 'Romper bloqueo';

  @override
  String fileLockedBy(String name, String time) {
    return 'Reservado por $name hasta $time';
  }

  @override
  String fileLockedByYou(String time) {
    return 'Tienes este archivo reservado hasta $time';
  }

  @override
  String fileLockHint(String board) {
    return 'Al reservarlo, nadie más en este $board puede subir versiones nuevas hasta que lo liberes.';
  }

  @override
  String activityFileVersionAdded(String actor, int number, String file) {
    return '$actor subió v$number de $file';
  }

  @override
  String activityFileVersionRestored(
    String actor,
    int from,
    int number,
    String file,
  ) {
    return '$actor restauró v$from de $file como v$number';
  }

  @override
  String get datePresetThisQuarter => 'Este trimestre';

  @override
  String get datePresetLastQuarter => 'Trimestre pasado';

  @override
  String get datePresetNextQuarter => 'Próximo trimestre';

  @override
  String get datePresetThisYear => 'Este año';

  @override
  String get datePresetLastYear => 'Año pasado';

  @override
  String get datePresetNextYear => 'Próximo año';

  @override
  String get datePresetThisEfy => 'Este año fiscal (EFY)';

  @override
  String get datePresetLastEfy => 'Año fiscal pasado (EFY)';

  @override
  String get datePresetNextEfy => 'Próximo año fiscal (EFY)';

  @override
  String get datePresetThisEfyQuarter => 'Este trimestre EFY';

  @override
  String get datePresetLastEfyQuarter => 'Trimestre EFY pasado';

  @override
  String get datePresetNextEfyQuarter => 'Próximo trimestre EFY';

  @override
  String get ecClockDay => 'día';

  @override
  String get ecClockNight => 'noche';

  @override
  String get ecPickerChooseMonth => 'Elegir mes';

  @override
  String get ecPickerPreviousMonth => 'Mes anterior';

  @override
  String get ecPickerNextMonth => 'Mes siguiente';

  @override
  String get ecPickerPreviousYear => 'Año anterior';

  @override
  String get ecPickerNextYear => 'Año siguiente';

  @override
  String ecPickerGregorianHint(String date) {
    return 'Gregoriano: $date';
  }

  @override
  String get packsTitle => 'Paquetes de soluciones';

  @override
  String get packsEntrySubtitle =>
      'Instala, actualiza y exporta configuraciones listas';

  @override
  String get packsAdminOnly =>
      'Solo los administradores pueden gestionar paquetes de soluciones.';

  @override
  String get packsTabGallery => 'Galería';

  @override
  String get packsTabInstalled => 'Instalados';

  @override
  String get packsTabExport => 'Exportar';

  @override
  String get packsTemplateBadge => 'Plantilla';

  @override
  String packsVersion(String version) {
    return 'Versión $version';
  }

  @override
  String packsNounCount(int count, String one, String many) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count $many',
      one: '1 $one',
    );
    return '$_temp0';
  }

  @override
  String packsColumnCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count columnas',
      one: '1 columna',
    );
    return '$_temp0';
  }

  @override
  String packsViewCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count vistas',
      one: '1 vista',
    );
    return '$_temp0';
  }

  @override
  String packsAutomationCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count automatizaciones',
      one: '1 automatización',
    );
    return '$_temp0';
  }

  @override
  String packsWorkflowCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count flujos de trabajo',
      one: '1 flujo de trabajo',
    );
    return '$_temp0';
  }

  @override
  String packsTeamCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count equipos',
      one: '1 equipo',
    );
    return '$_temp0';
  }

  @override
  String packsFolderCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count carpetas',
      one: '1 carpeta',
    );
    return '$_temp0';
  }

  @override
  String get packsPreview => 'Vista previa';

  @override
  String get packsInstall => 'Instalar';

  @override
  String packsUpgradeTo(String version) {
    return 'Actualizar a $version';
  }

  @override
  String get packsImportFile => 'Instalar desde archivo…';

  @override
  String get packsInvalidFile => 'Este archivo no es un paquete de soluciones.';

  @override
  String packsPreviewTitle(String name) {
    return '¿Instalar $name?';
  }

  @override
  String packsUpgradeTitle(String name, String from, String to) {
    return '¿Actualizar $name de $from a $to?';
  }

  @override
  String get packsWillCreate => 'Se creará';

  @override
  String get packsNothingNew => 'No hay nada nuevo que añadir.';

  @override
  String packsMissingFeatures(String features) {
    return 'Desactivado en esta organización: $features. Actívalo primero en la configuración de la organización.';
  }

  @override
  String packsConflict(String noun, String name) {
    return 'Ya existe un/a $noun llamado/a «$name».';
  }

  @override
  String get packsRenameOnConflict => 'Crear con otro nombre';

  @override
  String packsRenamedTo(String name) {
    return 'Se creará como «$name».';
  }

  @override
  String packsIncludeSampleItems(String items) {
    return 'Añadir $items de ejemplo';
  }

  @override
  String packsSettingsChange(String sections) {
    return 'Cambia la configuración de la organización: $sections';
  }

  @override
  String get packsUpgradeNote =>
      'Una actualización solo añade lo nuevo. Todo lo que cambiaste y todos tus datos se mantienen.';

  @override
  String packsSkipped(String list) {
    return 'Eliminado desde la última instalación, no se vuelve a crear: $list';
  }

  @override
  String get packsInstalling => 'Instalando…';

  @override
  String packsInstalledToast(String name) {
    return '$name instalado';
  }

  @override
  String get packsNoneInstalled => 'Aún no hay paquetes instalados.';

  @override
  String packsInstalledOn(String date) {
    return 'Instalado el $date';
  }

  @override
  String get packsUpToDate => 'Actualizado';

  @override
  String packsExportHint(String workspaces, String boards, String items) {
    return 'Elige $workspaces y $boards para empaquetarlos como un paquete que otra organización pueda instalar. No se incluyen personas, archivos ni vínculos entre $items.';
  }

  @override
  String get packsExportName => 'Nombre del paquete';

  @override
  String get packsExportVersion => 'Versión';

  @override
  String packsExportIncludeItems(String items) {
    return 'Incluir $items';
  }

  @override
  String get packsExportIncludeSettings =>
      'Incluir terminología, región y funciones';

  @override
  String get packsExportButton => 'Exportar paquete';

  @override
  String get packsExportSaved => 'Paquete guardado';

  @override
  String get packsExportCopied => 'Paquete copiado al portapapeles';

  @override
  String packsExportNothing(String workspace, String board) {
    return 'Selecciona al menos un/a $workspace o $board.';
  }

  @override
  String packsExportDone(String boards) {
    return 'Exportado: $boards';
  }

  @override
  String get packsRetry => 'Reintentar';

  @override
  String get colTypeApproval => 'Aprobación';

  @override
  String get boardColumnTypeApproval => 'aprobación';

  @override
  String get colTypeCurrency => 'Moneda';

  @override
  String get boardColumnTypeCurrency => 'moneda';

  @override
  String colSettingsFooterHintCurrency(String group, String groupCap) {
    return 'Total por moneda en cada $group';
  }

  @override
  String get approvalStateNotStarted => 'Sin iniciar';

  @override
  String get approvalStatePending => 'Pendiente';

  @override
  String get approvalStateApproved => 'Aprobado';

  @override
  String get approvalStateRejected => 'Rechazado';

  @override
  String get approvalStateWithdrawn => 'Retirado';

  @override
  String approvalStepOf(int step, int count) {
    return 'Paso $step de $count';
  }

  @override
  String approvalChipPending(int step, int count, String name) {
    return '$step/$count · $name';
  }

  @override
  String get approvalSubmit => 'Enviar a aprobación';

  @override
  String approvalSubmitHint(String item) {
    return 'Envía este $item a aprobación';
  }

  @override
  String get approvalResubmit => 'Reenviar';

  @override
  String get approvalApprove => 'Aprobar';

  @override
  String get approvalReject => 'Rechazar';

  @override
  String get approvalWithdraw => 'Retirar';

  @override
  String get approvalReassign => 'Reasignar';

  @override
  String get approvalReassignTitle => 'Reasignar aprobadores de este paso';

  @override
  String get approvalCommentHint => 'Comentario (opcional)';

  @override
  String get approvalCommentRequired => 'Añade un comentario para rechazar';

  @override
  String get approvalRuleAny => 'Cualquier aprobador';

  @override
  String get approvalRuleAll => 'Todos los aprobadores';

  @override
  String approvalRound(int round) {
    return 'Ronda $round';
  }

  @override
  String approvalDecisionApproved(String name) {
    return '$name aprobó';
  }

  @override
  String approvalDecisionRejected(String name) {
    return '$name rechazó';
  }

  @override
  String approvalWaitingFor(String names) {
    return 'Esperando a $names';
  }

  @override
  String approvalSubmittedBy(String name) {
    return 'Enviado por $name';
  }

  @override
  String approvalDue(String date) {
    return 'Vence $date';
  }

  @override
  String get approvalOverdue => 'Vencido';

  @override
  String get approvalHistory => 'Rondas anteriores';

  @override
  String get approvalNoSteps =>
      'Primero añade pasos de aprobación en la configuración de la columna.';

  @override
  String get approvalLocked =>
      'Bloqueado mientras la aprobación está pendiente';

  @override
  String get approvalSettingsSteps => 'Pasos';

  @override
  String get approvalSettingsAddStep => 'Añadir paso';

  @override
  String get approvalSettingsStepName => 'Nombre del paso';

  @override
  String get approvalSettingsApprovers => 'Aprobadores';

  @override
  String get approvalSettingsTeams => 'Equipos';

  @override
  String approvalSettingsPeopleColumns(String item) {
    return 'Columnas de personas del $item';
  }

  @override
  String approvalSettingsRoles(String board, String boardCap) {
    return 'Roles del $board';
  }

  @override
  String approvalSettingsRoleOwners(String board, String boardCap) {
    return 'Propietarios del $board';
  }

  @override
  String approvalSettingsRoleMembers(String board, String boardCap) {
    return 'Miembros del $board';
  }

  @override
  String get approvalSettingsRule => 'Regla';

  @override
  String get approvalSettingsDueDays => 'Vence en días (opcional)';

  @override
  String get approvalSettingsOnReject => 'Al rechazar';

  @override
  String get approvalSettingsOnRejectStop => 'Detener hasta reenviar';

  @override
  String get approvalSettingsOnRejectRestart => 'Volver al paso 1';

  @override
  String get approvalSettingsLockColumns =>
      'Bloquear columnas mientras está pendiente';

  @override
  String get approvalSettingsRequireComment => 'Exigir comentario al rechazar';

  @override
  String get approvalSettingsAllowSelf =>
      'El solicitante puede aprobar su propia solicitud';

  @override
  String get approvalSettingsNeedApprover =>
      'Cada paso necesita un nombre y al menos un aprobador';

  @override
  String get myWorkAwaitingApproval => 'Esperan mi aprobación';

  @override
  String notificationsApprovalRequested(String actor, String item) {
    return '$actor pide tu aprobación de \"$item\"';
  }

  @override
  String notificationsApprovalReminder(String item) {
    return 'Tu aprobación de \"$item\" está vencida';
  }

  @override
  String notificationsApprovalApproved(String item) {
    return '\"$item\" fue aprobado';
  }

  @override
  String notificationsApprovalRejected(String actor, String item) {
    return '$actor rechazó \"$item\"';
  }

  @override
  String activityApprovalSubmit(String actor, String column) {
    return '$actor envió $column a aprobación';
  }

  @override
  String activityApprovalResubmit(String actor, String column) {
    return '$actor reenvió $column';
  }

  @override
  String activityApprovalApprove(String actor, String column) {
    return '$actor aprobó $column';
  }

  @override
  String activityApprovalReject(String actor, String column) {
    return '$actor rechazó $column';
  }

  @override
  String activityApprovalWithdraw(String actor, String column) {
    return '$actor retiró $column';
  }

  @override
  String activityApprovalReassign(String actor, String column) {
    return '$actor reasignó aprobadores de $column';
  }

  @override
  String get currencyEnterAmount => 'Introduce un importe, p. ej. 1250.50';

  @override
  String get currencySettingsCode => 'Moneda (ISO 4217)';

  @override
  String get currencySettingsCodeInvalid =>
      'Usa un código de 3 letras como ETB';

  @override
  String get currencySettingsDisplay => 'Mostrar';

  @override
  String get currencyDisplaySymbol => 'Símbolo';

  @override
  String get currencyDisplayCode => 'Código';

  @override
  String get currencySettingsBudgetRole => 'Informe de presupuesto';

  @override
  String get budgetRoleNone => 'Sin informe';

  @override
  String get budgetRoleBudget => 'Presupuesto';

  @override
  String get budgetRoleCommitted => 'Comprometido';

  @override
  String get budgetRoleActual => 'Real';

  @override
  String get budgetAvailable => 'Disponible';

  @override
  String budgetPerGroup(String group) {
    return 'Por $group';
  }

  @override
  String get budgetEmpty =>
      'Marca columnas de moneda como Presupuesto, Comprometido o Real para ver el resumen.';

  @override
  String get boardMenuAgile => 'Backlog y sprints';

  @override
  String get colTypeSprint => 'Sprint';

  @override
  String get boardColumnTypeSprint => 'sprint';

  @override
  String colTypeItemType(String item, String itemCap) {
    return 'Tipo de $item';
  }

  @override
  String boardColumnTypeItemType(String item, String itemCap) {
    return 'tipo de $item';
  }

  @override
  String get agileTitle => 'Ágil';

  @override
  String get agileBacklog => 'Backlog';

  @override
  String get agileReleases => 'Versiones';

  @override
  String get agileReports => 'Informes';

  @override
  String get agileFeatureOff =>
      'Las funciones ágiles están desactivadas para tu organización.';

  @override
  String agileOwnersOnly(String board) {
    return 'Solo los propietarios del $board pueden cambiar la configuración ágil.';
  }

  @override
  String get agileSetupTitle => 'Configuración ágil';

  @override
  String get agileSettingsSaved => 'Configuración ágil guardada';

  @override
  String get agileSprintsSection => 'Sprints';

  @override
  String get agileEnableSprints => 'Activar sprints';

  @override
  String get agileEnableSprintsHint =>
      'Añade una columna Sprint y el backlog de planificación de sprints.';

  @override
  String get agileEstimateColumn =>
      'Columna de estimación (puntos de historia)';

  @override
  String get agileEstimateColumnHint =>
      'Una columna numérica; determina la capacidad y los informes en puntos.';

  @override
  String get agileStatusColumn => 'Columna de estado para informes';

  @override
  String get agileStatusColumnHint =>
      'Sus etiquetas de finalizado deciden qué cuenta como terminado.';

  @override
  String get agileFirstStatusColumn => 'Primera columna de estado';

  @override
  String agileItemTypes(String item, String itemCap) {
    return 'Tipos de $item';
  }

  @override
  String agileItemTypesHint(String items) {
    return 'Tipos como Historia o Error. Las columnas obligatorias deben completarse antes de que los $items puedan tener el tipo.';
  }

  @override
  String agileNoItemTypes(String item, String itemCap) {
    return 'Aún no hay tipos de $item.';
  }

  @override
  String get agileAddItemType => 'Añadir tipo';

  @override
  String get agileEditItemType => 'Editar tipo';

  @override
  String get agileItemTypeName => 'Nombre';

  @override
  String get agileItemTypeNameRequired => 'Escribe un nombre';

  @override
  String get agileItemTypeIcon => 'Icono';

  @override
  String get agileItemTypeColor => 'Color';

  @override
  String get agileRequiredColumns => 'Columnas obligatorias';

  @override
  String get agileRequiredColumnsHint =>
      'Deben completarse para asignar este tipo.';

  @override
  String agileRequires(String columns) {
    return 'Requiere: $columns';
  }

  @override
  String agileDefaultType(String items, String itemsCap) {
    return 'Tipo predeterminado para $items nuevos';
  }

  @override
  String agileFlaggedTitle(int count, String item, String items) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count $items heredados',
      one: '1 $item heredado',
    );
    return '$_temp0';
  }

  @override
  String get agileFlaggedHint =>
      'Se crearon antes de añadir una regla y aún les falta una columna obligatoria. No están bloqueados.';

  @override
  String agileMissing(String columns) {
    return 'Falta: $columns';
  }

  @override
  String agileMissingRequired(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Faltan $count columnas obligatorias',
      one: 'Falta 1 columna obligatoria',
    );
    return '$_temp0';
  }

  @override
  String get agileClearType => 'Quitar tipo';

  @override
  String get agileNoType => 'Sin tipo';

  @override
  String get agileOtherType => 'Otros';

  @override
  String agileBacklogEmpty(String items) {
    return 'No hay $items aquí. Arrastra $items para planificarlos.';
  }

  @override
  String agileSprintEmpty(String items, String itemsCap) {
    return 'Arrastra $items aquí para planificar este sprint.';
  }

  @override
  String agileCountAndPoints(
    int count,
    String item,
    String items,
    String points,
  ) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count $items',
      one: '1 $item',
    );
    return '$_temp0 · $points pts';
  }

  @override
  String get agileCreateSprint => 'Crear sprint';

  @override
  String get agileFilterAssignee => 'Responsable';

  @override
  String get agileFilterLabel => 'Etiqueta';

  @override
  String get agileClearFilters => 'Borrar filtros';

  @override
  String get agileDragToRank => 'Arrastra para ordenar';

  @override
  String agileItemOptions(String item, String itemCap) {
    return 'Opciones del $item';
  }

  @override
  String get agileNotEstimated => 'Sin estimar';

  @override
  String agileEstimateLabel(String points) {
    return 'Estimación $points';
  }

  @override
  String get agileMoveToTop => 'Mover arriba del todo';

  @override
  String get agileMoveToBottom => 'Mover al final';

  @override
  String get agileMoveToBacklog => 'Mover al backlog';

  @override
  String agileMoveToSprint(String name) {
    return 'Mover a $name';
  }

  @override
  String get agileFixVersions => 'Versiones de corrección';

  @override
  String get agileSprintActive => 'Activo';

  @override
  String get agileSprintPlanned => 'Planificado';

  @override
  String get agileSprintOptions => 'Opciones del sprint';

  @override
  String get agileNewSprint => 'Nuevo sprint';

  @override
  String get agileEditSprint => 'Editar sprint';

  @override
  String get agileSprintName => 'Nombre';

  @override
  String get agileSprintNameHint => 'Sprint 1';

  @override
  String get agileSprintGoal => 'Objetivo del sprint';

  @override
  String get agileSprintStartDate => 'Fecha de inicio';

  @override
  String get agileSprintEndDate => 'Fecha de fin';

  @override
  String get agileSprintCapacity => 'Capacidad (puntos)';

  @override
  String get agileSprintCapacityHint =>
      'Opcional. Avisa cuando los puntos comprometidos la superan.';

  @override
  String get agileCapacityInvalid => 'Escribe un número de puntos';

  @override
  String get agileSprintDatesOrder =>
      'La fecha de inicio no puede ser posterior a la de fin.';

  @override
  String get agileSprintDatesRequired =>
      'Define una fecha de inicio y de fin para iniciar el sprint.';

  @override
  String get agileNoDate => 'Sin fecha';

  @override
  String get agileStartSprint => 'Iniciar sprint';

  @override
  String get agileCompleteSprint => 'Completar sprint';

  @override
  String get agileCannotStartSprint => 'No se puede iniciar este sprint';

  @override
  String agileSprintAlreadyActive(String board, String boardCap) {
    return 'Ya hay otro sprint activo en este $board. Complétalo antes de iniciar uno nuevo.';
  }

  @override
  String agileSprintAlreadyActiveNamed(String name) {
    return '“$name” ya está activo. Solo puede haber un sprint a la vez: complétalo primero.';
  }

  @override
  String agileSprintStarted(String name) {
    return '$name iniciado';
  }

  @override
  String agileSprintCompleted(String name) {
    return '$name completado';
  }

  @override
  String agileDeleteSprintTitle(String name) {
    return '¿Eliminar $name?';
  }

  @override
  String agileDeleteSprintBody(String items, String itemsCap) {
    return 'Sus $items vuelven al backlog.';
  }

  @override
  String agileCompleteSprintTitle(String name) {
    return 'Completar $name';
  }

  @override
  String agileCompleteSummary(
    int done,
    int total,
    String donePoints,
    String points,
  ) {
    return '$done de $total terminados · $donePoints de $points puntos';
  }

  @override
  String get agileCompleteAllDone => 'Todo lo de este sprint está terminado.';

  @override
  String agileCompleteMoveOpen(int count, String item, String items) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Mover los $count $items sin terminar a:',
      one: 'Mover el $item sin terminar a:',
    );
    return '$_temp0';
  }

  @override
  String get agileMoveToNewSprint => 'Un sprint nuevo';

  @override
  String agileDaysLeft(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Quedan $count días',
      one: 'Queda 1 día',
    );
    return '$_temp0';
  }

  @override
  String get agileEndsToday => 'Termina hoy';

  @override
  String agileOverdueDays(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count días de retraso',
      one: '1 día de retraso',
    );
    return '$_temp0';
  }

  @override
  String agileProgressLabel(int percent) {
    return '$percent% terminado';
  }

  @override
  String agilePointsDone(String done, String total) {
    return '$done de $total puntos terminados';
  }

  @override
  String agileItemsDone(int done, int total) {
    return '$done de $total terminados';
  }

  @override
  String agileCommittedPoints(String points) {
    return 'Comprometido $points pts';
  }

  @override
  String agileCommittedOfCapacity(String points, String capacity) {
    return 'Comprometido $points / capacidad $capacity pts';
  }

  @override
  String agileOverCapacity(String points) {
    return '$points pts por encima de la capacidad';
  }

  @override
  String agileUnestimated(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count sin estimar',
      one: '1 sin estimar',
    );
    return '$_temp0';
  }

  @override
  String get agileNewRelease => 'Nueva versión';

  @override
  String get agileEditRelease => 'Editar versión';

  @override
  String get agileReleaseName => 'Nombre de la versión';

  @override
  String get agileReleaseNameRequired => 'Escribe un nombre de versión';

  @override
  String get agileReleaseDescription => 'Descripción';

  @override
  String get agileReleaseStartDate => 'Fecha de inicio';

  @override
  String get agileReleaseDate => 'Fecha de lanzamiento';

  @override
  String agileNoReleases(String items) {
    return 'Aún no hay versiones. Crea una y añádela a los $items como versión de corrección.';
  }

  @override
  String get agileReleased => 'Publicada';

  @override
  String get agileUnreleased => 'Sin publicar';

  @override
  String get agileRelease => 'Publicar';

  @override
  String get agileUnrelease => 'Marcar como no publicada';

  @override
  String get agileReleaseOptions => 'Opciones de la versión';

  @override
  String get agileReleaseNotes => 'Notas de la versión';

  @override
  String agileReleaseDone(String name) {
    return '$name publicada';
  }

  @override
  String agileDeleteReleaseTitle(String name) {
    return '¿Eliminar $name?';
  }

  @override
  String agileDeleteReleaseBody(String items, String itemsCap) {
    return 'Los $items conservan sus otras versiones de corrección.';
  }

  @override
  String agileUnresolvedTitle(int count, String item, String items) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count $items sin resolver',
      one: '1 $item sin resolver',
    );
    return '$_temp0';
  }

  @override
  String agileUnresolvedBody(String name, String items, String itemsCap) {
    return 'Estos $items de $name no están terminados. ¿Qué hacemos con ellos?';
  }

  @override
  String get agileUnresolvedMove => 'Moverlos a otra versión';

  @override
  String get agileUnresolvedRemove => 'Quitarlos de esta versión';

  @override
  String get agileUnresolvedKeep => 'Mantenerlos en esta versión';

  @override
  String agileAndMore(int count) {
    return 'y $count más';
  }

  @override
  String get agileCopyText => 'Copiar como texto';

  @override
  String get agileCopyMarkdown => 'Copiar como Markdown';

  @override
  String get agileCopied => 'Copiado al portapapeles';

  @override
  String agileReleaseNoItems(String items) {
    return 'Aún no hay $items en esta versión.';
  }

  @override
  String get agileDone => 'Terminado';

  @override
  String get agileNotDone => 'Sin terminar';

  @override
  String get agileReportPeriod => 'Periodo';

  @override
  String agileLastDays(int days) {
    return '$days d';
  }

  @override
  String get agileUnitPoints => 'puntos';

  @override
  String get agileUnitPointsCap => 'Puntos';

  @override
  String get agileReportBurndown => 'Burndown';

  @override
  String get agileReportBurnup => 'Burnup';

  @override
  String get agileReportVelocity => 'Velocidad';

  @override
  String get agileReportCumulativeFlow => 'Flujo acumulado';

  @override
  String get agileReportCreatedResolved => 'Creados vs. resueltos';

  @override
  String get agileCycleTime => 'Tiempo de ciclo';

  @override
  String get agileLeadTime => 'Tiempo de entrega';

  @override
  String get agileGroupDay => 'Diario';

  @override
  String get agileGroupMonth => 'Por mes';

  @override
  String get agileGroupQuarter => 'Por trimestre';

  @override
  String get agileGroupEcMonth => 'Por mes etíope';

  @override
  String get agileGroupEfyQuarter => 'Por trimestre del año fiscal etíope';

  @override
  String get agileReportNoStartedSprint =>
      'Inicia un sprint para ver su burndown.';

  @override
  String get agileReportNoSprintData => 'Aún no hay datos para este sprint.';

  @override
  String get agileReportNoClosedSprints =>
      'Completa un sprint para ver la velocidad.';

  @override
  String get agileReportNoData => 'Nada en este periodo.';

  @override
  String get agileReportNoDoneItems => 'No se terminó nada en este periodo.';

  @override
  String get agileSeriesRemaining => 'Restante';

  @override
  String get agileSeriesIdeal => 'Ideal';

  @override
  String get agileSeriesScope => 'Alcance';

  @override
  String get agileSeriesCompleted => 'Completado';

  @override
  String get agileSeriesCommitted => 'Comprometido';

  @override
  String get agileSeriesScopeChange => 'Cambio de alcance';

  @override
  String agileSeriesAverage(String value) {
    return 'Promedio $value';
  }

  @override
  String get agileSeriesCreated => 'Creados';

  @override
  String get agileSeriesResolved => 'Resueltos';

  @override
  String agileSeriesItemsByDays(String items, String itemsCap) {
    return '$itemsCap por días hasta terminar';
  }

  @override
  String get agileSeriesAboveP85 => 'Más lento que p85';

  @override
  String agileStatItems(String items, String itemsCap) {
    return '$items';
  }

  @override
  String get agileNoStatus => 'Sin estado';

  @override
  String agileDays(String days) {
    return '$days d';
  }

  @override
  String agileScopeChanges(String added, String removed, String unit) {
    return 'Cambios de alcance: +$added / −$removed $unit';
  }

  @override
  String agileBurndownSummary(String remaining, String committed, String unit) {
    return 'Gráfico burndown: quedan $remaining de $committed $unit.';
  }

  @override
  String agileBurnupSummary(String completed, String scope, String unit) {
    return 'Gráfico burnup: $completed de $scope $unit completados.';
  }

  @override
  String agileVelocitySummary(int count, String average, String unit) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Gráfico de velocidad: $count sprints',
      one: 'Gráfico de velocidad: 1 sprint',
    );
    return '$_temp0, promedio de $average $unit completados.';
  }

  @override
  String agileFlowSummary(String counts) {
    return 'Gráfico de flujo acumulado. Ahora: $counts.';
  }

  @override
  String agileCycleSummary(
    String kind,
    int count,
    String p50,
    String p85,
    String p95,
    String items,
    String itemsCap,
  ) {
    return '$kind de $count $items: mediana $p50, percentil 85 $p85, percentil 95 $p95.';
  }

  @override
  String agileCreatedResolvedSummary(int created, int resolved) {
    return 'Creados vs. resueltos: $created creados, $resolved resueltos.';
  }

  @override
  String get errStaleVersion => 'Otra persona cambió esto; se ha recargado';

  @override
  String get errFileLocked => 'Otra persona tiene este archivo bloqueado';

  @override
  String get errFeatureDisabled =>
      'Esta función está desactivada en tu organización';

  @override
  String errApprovalLocked(String columns) {
    return '$columns está bloqueado mientras su aprobación esté pendiente';
  }

  @override
  String get errApprovalNotApprover => 'No eres aprobador de este paso';

  @override
  String get errApprovalSelfApproval => 'No puedes aprobar tu propia solicitud';

  @override
  String get errApprovalForbidden =>
      'Solo el solicitante o un propietario puede hacerlo';

  @override
  String get errApprovalInvalidState =>
      'Esta aprobación ya avanzó; actualiza para ver su estado';

  @override
  String get errApprovalNotConfigured =>
      'Esta columna de aprobación aún no tiene pasos';

  @override
  String get errApprovalNoApprovers => 'Nadie puede aprobar este paso todavía';

  @override
  String get errApprovalCommentRequired => 'Añade un comentario para continuar';

  @override
  String errWorkflowTransition(String from, String to) {
    return 'El flujo de trabajo no permite pasar de $from a $to';
  }

  @override
  String get errWorkflowConditionFailed =>
      'Este cambio de estado no cumple las condiciones del flujo de trabajo';

  @override
  String errRequiredColumns(String columns) {
    return 'Primero completa $columns.';
  }

  @override
  String get errAccountReadOnly => 'Tu rol en la cuenta solo permite ver';

  @override
  String errBoardViewer(String board, String boardCap) {
    return 'Solo puedes ver este $board';
  }

  @override
  String errBoardViewOnly(String board, String boardCap) {
    return 'Ahora solo los propietarios pueden editar este $board';
  }

  @override
  String errBoardStructureLocked(String groups, String groupsCap) {
    return 'Solo los propietarios pueden cambiar columnas, $groups y vistas aquí';
  }

  @override
  String get errBoardAssignedRowsOnly =>
      'Solo puedes editar filas asignadas a ti o a tu equipo';

  @override
  String errBoardOwnerRequired(String board, String boardCap) {
    return 'Solo los propietarios del $board pueden hacerlo';
  }

  @override
  String get errColumnEditRestricted =>
      'No tienes permiso para editar esta columna';

  @override
  String get errColumnViewRestricted =>
      'No tienes permiso para ver esta columna';

  @override
  String errWorkspaceClosed(String workspace, String workspaceCap) {
    return 'Este $workspace está cerrado para no miembros';
  }

  @override
  String errWorkspaceOwnerRequired(String workspace, String workspaceCap) {
    return 'Solo los propietarios del $workspace pueden hacerlo';
  }

  @override
  String get errTeamManagerRequired =>
      'Solo los propietarios del equipo pueden hacerlo';

  @override
  String get errAdminRequired => 'Solo los administradores pueden hacerlo';

  @override
  String errAutomationCreatorLostAccess(String board, String boardCap) {
    return 'El propietario de la automatización ya no puede editar este $board';
  }

  @override
  String get errRateLimited =>
      'Demasiadas solicitudes; inténtalo de nuevo en un momento';

  @override
  String get errWorkflowOnlyAssignees =>
      'Solo las personas asignadas pueden hacer este cambio.';

  @override
  String errWorkflowOnlyOwners(String board, String boardCap) {
    return 'Solo los propietarios del $board pueden hacer este cambio.';
  }

  @override
  String get errWorkflowBlocked => 'Está bloqueado por trabajo sin terminar.';

  @override
  String errWorkflowApprovalRequired(String columns) {
    return 'Primero debe aprobarse $columns.';
  }

  @override
  String get errUnknownColumn => 'una columna';

  @override
  String get errNoStatus => 'sin estado';

  @override
  String presenceViewingNow(String names) {
    return 'Viendo ahora: $names';
  }

  @override
  String get workflowPickerHint =>
      'Solo se muestran los cambios que permite este flujo de trabajo';

  @override
  String get workflowPickerNoMoves =>
      'El flujo de trabajo no permite otro estado desde aquí';

  @override
  String get autoMissingColumn => 'una columna eliminada';

  @override
  String get autoMissingLabel => 'una etiqueta eliminada';

  @override
  String autoMissingGroup(String group, String groupCap) {
    return 'un $group eliminado';
  }

  @override
  String get autoValueEmpty => 'vacío';

  @override
  String get autoValueChecked => 'marcado';

  @override
  String get autoValueSet => 'un valor';

  @override
  String get autoAnd => 'y';

  @override
  String autoTrigItemCreated(String item) {
    return 'Cuando se crea un nuevo $item';
  }

  @override
  String autoTrigColumnChanged(String column) {
    return 'Cuando cambia $column';
  }

  @override
  String autoTrigColumnCleared(String column) {
    return 'Cuando se vacía $column';
  }

  @override
  String autoTrigColumnChangedTo(String column, String value) {
    return 'Cuando $column cambia a $value';
  }

  @override
  String autoTrigStatusFromTo(String column, String from, String to) {
    return 'Cuando $column cambia de $from a $to';
  }

  @override
  String autoTrigStatusFrom(String column, String from) {
    return 'Cuando $column deja de ser $from';
  }

  @override
  String autoTrigMovedAnyGroup(String item, String group) {
    return 'Cuando el $item pasa a otro $group';
  }

  @override
  String autoTrigMovedToGroup(String item, String group) {
    return 'Cuando el $item pasa a $group';
  }

  @override
  String autoTrigPersonAssigned(String column) {
    return 'Cuando se asigna a alguien en $column';
  }

  @override
  String autoTrigUserAssigned(String user, String column) {
    return 'Cuando se asigna a $user en $column';
  }

  @override
  String autoTrigUpdatePosted(String update) {
    return 'Cuando se publica una nueva $update';
  }

  @override
  String autoTrigDateArrives(String column) {
    return 'Cuando llega $column';
  }

  @override
  String autoTrigDaysBefore(int count, String column) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count días',
      one: '1 día',
    );
    return '$_temp0 antes de $column';
  }

  @override
  String autoTrigDaysAfter(int count, String column) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count días',
      one: '1 día',
    );
    return '$_temp0 después de $column';
  }

  @override
  String autoAtTime(String sentence, String time) {
    return '$sentence a las $time';
  }

  @override
  String autoTrigEveryDay(String time) {
    return 'Cada día a las $time';
  }

  @override
  String autoTrigEveryWeek(String days, String time) {
    return 'Cada semana el $days a las $time';
  }

  @override
  String autoTrigEveryMonth(String day, String time) {
    return 'Cada mes el día $day a las $time';
  }

  @override
  String autoTrigItemArchived(String item) {
    return 'Cuando se archiva el $item';
  }

  @override
  String get autoTrigFileVersion =>
      'Cuando se sube una nueva versión de un archivo';

  @override
  String autoTrigFileVersionIn(String column) {
    return 'Cuando se sube una nueva versión de un archivo en $column';
  }

  @override
  String autoTrigApproved(String column) {
    return 'Cuando se aprueba $column';
  }

  @override
  String autoTrigRejected(String column) {
    return 'Cuando se rechaza $column';
  }

  @override
  String autoTrigAnyStep(String column) {
    return 'Cuando $column llega a cualquier paso';
  }

  @override
  String autoTrigStep(String column, int step) {
    return 'Cuando $column llega al paso $step';
  }

  @override
  String autoActNotify(String recipients) {
    return 'notificar a $recipients';
  }

  @override
  String autoActSetToday(String column) {
    return 'poner $column en hoy';
  }

  @override
  String autoActSetTodayPlus(String column, int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count días',
      one: '1 día',
    );
    return 'poner $column en hoy + $_temp0';
  }

  @override
  String autoActSetTodayMinus(String column, int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count días',
      one: '1 día',
    );
    return 'poner $column en hoy − $_temp0';
  }

  @override
  String autoActAssignTriggerUser(String column) {
    return 'asignar en $column a quien lo activó';
  }

  @override
  String autoActAssignCreator(String item, String column) {
    return 'asignar en $column al creador del $item';
  }

  @override
  String autoActSetColumn(String column, String value) {
    return 'poner $column en $value';
  }

  @override
  String autoActClear(String column) {
    return 'vaciar $column';
  }

  @override
  String autoActMoveToGroup(String item, String group) {
    return 'mover el $item a $group';
  }

  @override
  String autoActMoveToBoard(String item, String board) {
    return 'mover el $item a $board';
  }

  @override
  String autoAnotherBoard(String board) {
    return 'otro $board';
  }

  @override
  String autoActDuplicate(String item) {
    return 'duplicar el $item';
  }

  @override
  String autoActCreateItem(String item, String group) {
    return 'crear un nuevo $item en $group';
  }

  @override
  String autoActCreateSubitem(String subitem) {
    return 'crear un nuevo $subitem';
  }

  @override
  String autoActArchive(String item) {
    return 'archivar el $item';
  }

  @override
  String autoActDelete(String item) {
    return 'eliminar el $item';
  }

  @override
  String autoActPostUpdate(String update) {
    return 'publicar una nueva $update';
  }

  @override
  String autoActSubmitApproval(String column) {
    return 'enviar $column a aprobación';
  }

  @override
  String autoRecipientColumn(String column) {
    return 'las personas de $column';
  }

  @override
  String autoRecipientCreator(String item) {
    return 'el creador del $item';
  }

  @override
  String get autoRecipientTriggerUser => 'quien lo activó';

  @override
  String get autoRecipientNobody => 'nadie todavía';

  @override
  String autoRuleSentence(String when, String then) {
    return '$when, $then';
  }

  @override
  String autoRuleSentenceIf(String when, int count, String then) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'se cumplen $count condiciones',
      one: 'se cumple 1 condición',
    );
    return '$when, si $_temp0, $then';
  }

  @override
  String get autoErrPickColumn => 'Elige una columna del tipo adecuado';

  @override
  String get autoErrColumnGone => 'Esta columna ya no existe';

  @override
  String get autoErrLabelGone => 'Esta etiqueta ya no existe';

  @override
  String autoErrPickGroup(String group) {
    return 'Elige un $group';
  }

  @override
  String autoErrGroupGone(String group) {
    return 'Este $group ya no existe';
  }

  @override
  String get autoErrText => 'Escribe algo aquí';

  @override
  String get autoErrTooLong => 'Es demasiado largo';

  @override
  String get autoErrReadOnlyColumn =>
      'Una automatización no puede cambiar esta columna';

  @override
  String get autoErrOffset => 'Usa un número de días entre −365 y 365';

  @override
  String get autoErrTime => 'Usa una hora como 09:00';

  @override
  String get autoErrValue => 'Elige un valor';

  @override
  String get autoErrWeekdays => 'Elige al menos un día de la semana';

  @override
  String get autoErrDayOfMonth => 'Elige un día entre 1 y 31';

  @override
  String get autoErrStep => 'Esta aprobación no tiene ese paso';

  @override
  String autoErrNoConditions(String item, String itemCap) {
    return 'Las reglas programadas sin $item no pueden tener condiciones';
  }

  @override
  String autoErrTooMany(int count) {
    return 'Puedes añadir como máximo $count';
  }

  @override
  String get autoErrNoActions => 'Añade al menos una acción';

  @override
  String autoErrAfterTerminal(String item, String board, String boardCap) {
    return 'Nada puede seguir a la acción anterior: el $item ya salió del $board';
  }

  @override
  String autoErrNeedsItem(String item) {
    return 'Añade antes una acción “crear $item”';
  }

  @override
  String autoErrArchived(String item) {
    return 'Esto no puede actuar sobre un $item archivado';
  }

  @override
  String get autoErrNoTriggerUser =>
      'Las reglas programadas no tienen “quien lo activó”';

  @override
  String autoErrNoItemYet(String item) {
    return 'Todavía no hay ningún $item del que tomar destinatarios';
  }

  @override
  String get autoErrRecipients => 'Elige al menos un destinatario';

  @override
  String autoErrSubitemMove(String subitems) {
    return 'Los $subitems se mueven con su elemento principal';
  }

  @override
  String autoErrPickBoard(String board) {
    return 'Elige un $board';
  }

  @override
  String autoErrSameBoard(String item, String board) {
    return 'El $item ya está en este $board';
  }

  @override
  String autoErrNestedSubitems(String subitems) {
    return 'Los $subitems no se pueden anidar';
  }

  @override
  String recipeStatusChangeNotify(String status, String label, String people) {
    return 'Cuando $status cambie a $label, notificar a $people';
  }

  @override
  String recipeStatusChangeMoveGroup(
    String status,
    String label,
    String item,
    String group,
  ) {
    return 'Cuando $status cambie a $label, mover el $item a $group';
  }

  @override
  String recipeStatusChangeNotifyAndMove(
    String status,
    String label,
    String people,
    String item,
    String group,
  ) {
    return 'Cuando $status cambie a $label, notificar a $people y mover el $item a $group';
  }

  @override
  String recipeStatusChangeArchive(String status, String label, String item) {
    return 'Cuando $status cambie a $label, archivar el $item';
  }

  @override
  String recipeStatusChangeMoveBoard(
    String status,
    String label,
    String item,
    String target,
  ) {
    return 'Cuando $status cambie a $label, mover el $item a $target';
  }

  @override
  String recipeStatusFromToNotify(
    String status,
    String from,
    String to,
    String people,
  ) {
    return 'Cuando $status cambie de $from a $to, notificar a $people';
  }

  @override
  String recipeStatusChangeCreateItem(
    String status,
    String label,
    String item,
    String group,
  ) {
    return 'Cuando $status cambie a $label, crear un nuevo $item en $group';
  }

  @override
  String recipeStatusChangeDuplicate(String status, String label, String item) {
    return 'Cuando $status cambie a $label, duplicar el $item';
  }

  @override
  String recipeItemCreatedAssignCreator(String item, String peopleColumn) {
    return 'Cuando se cree un nuevo $item, asignar a su creador en $peopleColumn';
  }

  @override
  String recipeItemCreatedNotify(String item, String people) {
    return 'Cuando se cree un nuevo $item, notificar a $people';
  }

  @override
  String recipeItemCreatedSetStatus(String item, String status, String label) {
    return 'Cuando se cree un nuevo $item, poner $status en $label';
  }

  @override
  String recipeItemCreatedSetDate(String item, String date, String days) {
    return 'Cuando se cree un nuevo $item, poner $date en hoy más $days días';
  }

  @override
  String recipePersonAssignedNotify(String peopleColumn) {
    return 'Cuando se asigne a alguien en $peopleColumn, notificarle';
  }

  @override
  String recipeDateArrivesNotify(String date, String peopleColumn) {
    return 'Cuando llegue $date, notificar a $peopleColumn';
  }

  @override
  String recipeDateBeforeNotify(
    String days,
    String date,
    String time,
    String peopleColumn,
  ) {
    return '$days días antes de $date a las $time, notificar a $peopleColumn';
  }

  @override
  String recipeDatePassedNotDoneNotify(
    String date,
    String status,
    String label,
    String peopleColumn,
  ) {
    return 'Cuando $date haya pasado y $status no sea $label, notificar a $peopleColumn';
  }

  @override
  String recipeDateArrivesSetStatus(String date, String status, String label) {
    return 'Cuando llegue $date, poner $status en $label';
  }

  @override
  String recipeRecurringCreateItem(
    String frequency,
    String time,
    String item,
    String group,
    String name,
  ) {
    return 'Cada $frequency a las $time, crear un nuevo $item en $group llamado $name';
  }

  @override
  String recipeMovedToGroupSetStatus(
    String item,
    String group,
    String status,
    String label,
  ) {
    return 'Cuando el $item pase a $group, poner $status en $label';
  }

  @override
  String recipeMovedToGroupNotify(String item, String group, String people) {
    return 'Cuando el $item pase a $group, notificar a $people';
  }

  @override
  String recipeSubitemCreatedNotify(String subitem, String people) {
    return 'Cuando se cree un nuevo $subitem, notificar a $people';
  }

  @override
  String recipeUpdatePostedNotify(String update, String peopleColumn) {
    return 'Cuando se publique una nueva $update, notificar a $peopleColumn';
  }

  @override
  String recipeColumnChangeNotify(String column, String people) {
    return 'Cuando cambie $column, notificar a $people';
  }

  @override
  String recipeCheckboxCheckedSetStatus(
    String checkbox,
    String status,
    String label,
  ) {
    return 'Cuando se marque $checkbox, poner $status en $label';
  }

  @override
  String recipeItemArchivedNotify(String item, String people) {
    return 'Cuando se archive el $item, notificar a $people';
  }

  @override
  String get autoPickerEmpty => 'Todavía no hay nada que elegir';

  @override
  String get autoPickColumn => 'Elige una columna';

  @override
  String autoPickColumnNone(String board, String boardCap) {
    return 'Este $board aún no tiene una columna del tipo adecuado';
  }

  @override
  String get autoPickLabel => 'Elige una etiqueta';

  @override
  String get autoPickLabelFirst => 'Primero elige la columna de estado';

  @override
  String autoPickGroup(String group) {
    return 'Elige un $group';
  }

  @override
  String get autoPickPeople => 'Elige personas';

  @override
  String get autoPickTeams => 'Equipos';

  @override
  String get autoPickTeamHint => 'Añade a todo el equipo';

  @override
  String get autoTeamLoadFailed => 'No se pudo cargar el equipo';

  @override
  String autoErrRange(int min, int max) {
    return 'Usa un número entero entre $min y $max';
  }

  @override
  String get autoPickWeekdays => 'Elige días de la semana';

  @override
  String get autoPickFrequency => 'Con qué frecuencia';

  @override
  String get autoFreqDaily => 'día';

  @override
  String get autoFreqWeekly => 'semana';

  @override
  String get autoFreqMonthly => 'mes';

  @override
  String autoPickBoard(String board) {
    return 'Elige un $board';
  }

  @override
  String get autoCatStatus => 'Estado';

  @override
  String autoCatItems(String items, String itemsCap) {
    return '$itemsCap';
  }

  @override
  String get autoCatDates => 'Fechas';

  @override
  String get autoCatRecurring => 'Recurrentes';

  @override
  String get autoCatNotifications => 'Notificaciones';

  @override
  String get autoCatAssignments => 'Asignaciones';

  @override
  String get autoCatAll => 'Todas';

  @override
  String get recipeFieldMessage => 'Mensaje';

  @override
  String get recipeFieldName => 'Nombre';

  @override
  String get recipeFieldTime => 'Hora';

  @override
  String get recipeFieldWeekdays => 'Días de la semana';

  @override
  String get recipeFieldDayOfMonth => 'Día del mes';

  @override
  String get recipeFieldDays => 'Días';

  @override
  String get recipeOptions => 'Opciones';

  @override
  String get recipeDefaultHint => 'Déjalo vacío para usar el predeterminado';

  @override
  String get recipeUse => 'Usar esta receta';

  @override
  String get recipeCreate => 'Crear automatización';

  @override
  String get recipeFillBlanks => 'Toca cada espacio para completarlo';

  @override
  String get recipeSearch => 'Buscar recetas';

  @override
  String get autoBlankColumn => 'columna';

  @override
  String get autoBlankLabel => 'algo';

  @override
  String get autoBlankSomeone => 'alguien';

  @override
  String get autoBlankStatus => 'estado';

  @override
  String get autoBlankPerson => 'persona';

  @override
  String get autoBlankDate => 'fecha';

  @override
  String get autoBlankCheckbox => 'casilla';

  @override
  String get autoFixFields => 'Corrige los campos marcados para continuar';

  @override
  String get autoWhen => 'Cuando';

  @override
  String get autoIf => 'Si';

  @override
  String get autoThen => 'Entonces';

  @override
  String get autoAnyColumn => 'cualquier columna';

  @override
  String get autoAnyLabel => 'cualquiera';

  @override
  String get autoChangesTo => 'Cambia a';

  @override
  String get autoAnyChange => 'cualquier cambio';

  @override
  String get autoIsCleared => 'se vacía';

  @override
  String get autoSpecificValue => 'un valor concreto…';

  @override
  String get autoWhenExactly => 'Cuándo exactamente';

  @override
  String get autoCustomDays => 'Personalizado…';

  @override
  String get autoCustomDaysHint => 'Días (negativo = antes)';

  @override
  String get autoTimeFromCell => 'la hora de la fecha o, si no, 09:00';

  @override
  String get autoTimePick => 'Elegir una hora…';

  @override
  String get autoPickStep => 'Paso';

  @override
  String get autoAnyStep => 'cualquier paso';

  @override
  String autoStepN(int n) {
    return 'paso $n';
  }

  @override
  String get autoFieldColumn => 'Columna';

  @override
  String get autoFieldStatusColumn => 'Columna de estado';

  @override
  String get autoFieldFrom => 'De';

  @override
  String get autoFieldTo => 'A';

  @override
  String autoAnyGroup(String group) {
    return 'cualquier $group';
  }

  @override
  String get autoFieldPeopleColumn => 'Columna de personas';

  @override
  String get autoFieldPerson => 'Persona';

  @override
  String get autoAnyone => 'cualquiera';

  @override
  String get autoFieldDateColumn => 'Columna de fecha';

  @override
  String get autoFieldFilesColumn => 'Columna de archivos';

  @override
  String get autoFieldApprovalColumn => 'Columna de aprobación';

  @override
  String autoDefaultMessage(String token) {
    return '“$token” requiere tu atención';
  }

  @override
  String autoDefaultItemName(String token) {
    return 'Seguimiento: $token';
  }

  @override
  String get autoFieldValue => 'Valor';

  @override
  String get autoValueToday => 'hoy';

  @override
  String get autoValueTodayPlus => 'hoy más algunos días…';

  @override
  String get autoValueFixed => 'una fecha concreta…';

  @override
  String get autoValuePeople => 'personas concretas…';

  @override
  String autoValueTodayOffset(String offset) {
    return 'hoy $offset días';
  }

  @override
  String autoTemplateHint(String tokens) {
    return 'Puedes usar $tokens';
  }

  @override
  String get autoFieldRecipients => 'Destinatarios';

  @override
  String get autoAddPeopleMode => 'Añadir a las personas que ya hay';

  @override
  String get autoFieldBody => 'Texto';

  @override
  String get autoTimezone => 'Zona horaria';

  @override
  String get autoName => 'Nombre';

  @override
  String get autoNameHint => 'Opcional: por defecto, la frase';

  @override
  String get autoNoConditions => 'Sin condiciones: se ejecuta siempre';

  @override
  String get autoAddCondition => 'Añadir condición';

  @override
  String get autoAddAction => 'Añadir acción';

  @override
  String get autoEnabled => 'Activada';

  @override
  String get autoTest => 'Probar';

  @override
  String get autoPickTrigStatus => 'Cuando cambia un estado';

  @override
  String get autoPickTrigColumn => 'Cuando cambia una columna';

  @override
  String get autoPickTrigPerson => 'Cuando se asigna a alguien';

  @override
  String get autoPickTrigDate => 'Cuando llega una fecha';

  @override
  String get autoPickTrigSchedule => 'Según un horario';

  @override
  String get autoPickTrigApproved => 'Cuando se aprueba una aprobación';

  @override
  String get autoPickTrigRejected => 'Cuando se rechaza una aprobación';

  @override
  String get autoPickTrigStep => 'Cuando empieza un paso de aprobación';

  @override
  String get autoPickActNotify => 'Notificar';

  @override
  String get autoPickActSet => 'Poner un valor en una columna';

  @override
  String get autoPickActClear => 'Vaciar una columna';

  @override
  String get autoPickActAssignCreator => 'Asignar al creador';

  @override
  String autoPickActMoveGroup(String group) {
    return 'Mover a un $group';
  }

  @override
  String autoPickActMoveBoard(String board) {
    return 'Mover a otro $board';
  }

  @override
  String autoPickActCreate(String item) {
    return 'Crear un nuevo $item';
  }

  @override
  String get autoPickActSubmit => 'Enviar a aprobación';

  @override
  String get autoOnTheDay => 'el mismo día';

  @override
  String autoDaysBefore(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count días antes',
      one: '1 día antes',
    );
    return '$_temp0';
  }

  @override
  String autoDaysAfter(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count días después',
      one: '1 día después',
    );
    return '$_temp0';
  }

  @override
  String get autoEveryDay => 'cada día';

  @override
  String get autoEveryWeek => 'cada semana';

  @override
  String get autoEveryMonth => 'cada mes';

  @override
  String get autoMoveUp => 'Subir';

  @override
  String get autoMoveDown => 'Bajar';

  @override
  String get autoDryRunTitle => 'Prueba';

  @override
  String autoDryRunPick(String item) {
    return 'Elige un $item para ver qué pasaría. No se cambia nada.';
  }

  @override
  String autoDryRunFor(String name) {
    return 'Prueba con “$name”';
  }

  @override
  String get autoDryRunNothingWritten =>
      'Es una vista previa: no se cambió ni envió nada.';

  @override
  String get autoDryRunWouldRun =>
      'Se cumplen las condiciones: se ejecutarían estas acciones';

  @override
  String get autoDryRunWouldSkip =>
      'No se cumplen las condiciones: la regla se omitiría';

  @override
  String autoDryRunFireAt(String date, String time) {
    return 'Se activaría el $date a las $time';
  }

  @override
  String autoDryRunRecipients(String names) {
    return 'Para: $names';
  }

  @override
  String get autoRunSucceeded => 'Correcta';

  @override
  String get autoRunFailed => 'Fallida';

  @override
  String get autoRunSkipped => 'Omitida';

  @override
  String get autoRunStopped => 'Detenida';

  @override
  String get autoRunRunning => 'En curso';

  @override
  String get autoReasonCondition => 'no se cumplieron las condiciones';

  @override
  String autoReasonItemGone(String item, String itemCap) {
    return 'el $item ya no estaba';
  }

  @override
  String get autoReasonLoop => 'se evitó un bucle de automatizaciones';

  @override
  String get autoReasonRateLimited => 'demasiadas ejecuciones este minuto';

  @override
  String get autoReasonCreatorLost =>
      'el propietario perdió el acceso y se desactivó';

  @override
  String autoReasonInvalidConfig(String board, String boardCap) {
    return 'la regla ya no encaja con el $board y se desactivó';
  }

  @override
  String autoReasonBoardInactive(String board, String boardCap) {
    return 'el $board está archivado o eliminado';
  }

  @override
  String get autoReasonActionFailed => 'se rechazó una acción';

  @override
  String get autoRunsEmpty => 'Todavía no hay ejecuciones';

  @override
  String autoRunNoItem(String item) {
    return 'sin $item';
  }

  @override
  String autoRunItemGone(String item) {
    return 'un $item eliminado';
  }

  @override
  String get autoRunNoActions => 'No se ejecutó ninguna acción';

  @override
  String get autoTitle => 'Automatizaciones';

  @override
  String get autoFeatureOff => 'Las automatizaciones están desactivadas';

  @override
  String get autoLoadFailed => 'No se pudieron cargar las automatizaciones';

  @override
  String get autoNew => 'Nueva automatización';

  @override
  String get autoEdit => 'Editar automatización';

  @override
  String get autoRunLog => 'Registro de ejecuciones';

  @override
  String get autoSaved => 'Automatización guardada';

  @override
  String get autoDeleteTitle => '¿Eliminar esta automatización?';

  @override
  String get autoTabRules => 'Reglas';

  @override
  String get autoTabRecipes => 'Recetas';

  @override
  String get autoEmptyTitle => 'Todavía no hay automatizaciones';

  @override
  String autoEmptyBody(String board) {
    return 'Deja que este $board haga el trabajo repetitivo: empieza con una receta o crea tu propia regla.';
  }

  @override
  String get autoBrowseRecipes => 'Ver recetas';

  @override
  String autoRunCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Se ejecutó $count veces',
      one: 'Se ejecutó una vez',
      zero: 'Nunca se ejecutó',
    );
    return '$_temp0';
  }

  @override
  String autoLastRun(String when) {
    return 'última $when';
  }

  @override
  String autoNextRun(String when) {
    return 'próxima $when';
  }

  @override
  String autoDisabledCreator(String board, String boardCap) {
    return 'Desactivada: su propietario ya no puede editar este $board. Al activarla, pasas a ser el propietario.';
  }

  @override
  String autoDisabledInvalid(String message) {
    return 'Desactivada: $message Edítala para corregirla.';
  }

  @override
  String get wfMenu => 'Flujo de trabajo';

  @override
  String wfTitle(String column) {
    return 'Flujo de trabajo · $column';
  }

  @override
  String wfIntro(String items) {
    return 'Decide qué estado puede seguir a cuál y quién puede avanzar los $items.';
  }

  @override
  String get wfEnforce => 'Aplicar este flujo de trabajo';

  @override
  String get wfStartLabels => 'Etiquetas iniciales';

  @override
  String wfStartHint(String items) {
    return 'Disponibles sin estado; los nuevos $items empiezan en la primera. Ninguna = cualquier etiqueta.';
  }

  @override
  String get wfDoneLabels => 'Etiquetas de terminado';

  @override
  String get wfDoneHint => 'Se usan en informes y comprobaciones de terminado.';

  @override
  String get wfAllowClear => 'Permitir vaciar el estado';

  @override
  String get wfTransitions => 'Cambios permitidos';

  @override
  String get wfNoTransitions =>
      'Aún no hay cambios permitidos: solo se pueden poner etiquetas iniciales.';

  @override
  String get wfAddTransition => 'Añadir cambio';

  @override
  String get wfRemove => 'Quitar flujo de trabajo';

  @override
  String get wfRemoveTitle => '¿Quitar este flujo de trabajo?';

  @override
  String get wfRemoveBody =>
      'Cualquiera que pueda editar podrá volver a poner cualquier estado.';

  @override
  String get wfSaved => 'Flujo de trabajo guardado';

  @override
  String get wfErrEmptyTargets =>
      'Cada cambio necesita al menos una etiqueta de destino';

  @override
  String get wfAny => 'Cualquiera';

  @override
  String get wfAnyIncludingEmpty => 'Cualquiera (incluido sin estado)';

  @override
  String get wfFromTo => 'De ↓ / A →';

  @override
  String get wfTransition => 'Cambio';

  @override
  String get wfFrom => 'De';

  @override
  String get wfTo => 'A';

  @override
  String get wfConditions => 'Solo si';

  @override
  String get wfOnlyAssignees => 'Solo las personas asignadas';

  @override
  String wfOnlyAssigneesIn(String columns) {
    return 'Solo las personas de $columns';
  }

  @override
  String wfOnlyOwners(String board, String boardCap) {
    return 'Solo los propietarios del $board';
  }

  @override
  String wfRequiredFilled(String columns) {
    return '$columns completado';
  }

  @override
  String wfApprovedFirst(String columns) {
    return '$columns aprobado';
  }

  @override
  String get wfNotBlocked => 'Sin bloqueos';

  @override
  String wfNotBlockedHint(String item) {
    return 'Se rechaza mientras un $item que lo bloquea no esté terminado';
  }

  @override
  String get wfNone => 'Ninguna';

  @override
  String get wfAssigneeColumn => 'Columna de personas asignadas';

  @override
  String get wfAnyPeopleColumn => 'Cualquier columna de personas';

  @override
  String get wfRequiredColumns => 'Columnas obligatorias completadas';

  @override
  String get wfRequiresApproval => 'Requiere aprobación aprobada';

  @override
  String get acctSecurityTitle => 'Seguridad e inicio de sesión';

  @override
  String get acct2faTitle => 'Verificación en dos pasos';

  @override
  String get acct2faBlurb =>
      'Pide un código de una app de autenticación al iniciar sesión con contraseña.';

  @override
  String get acct2faTurnOn => 'Activar la verificación en dos pasos';

  @override
  String get acct2faDisable => 'Desactivar la verificación en dos pasos';

  @override
  String get acct2faDisabled => 'La verificación en dos pasos está desactivada';

  @override
  String get acct2faScan =>
      'Escanea este código QR con una app de autenticación (Google Authenticator, Microsoft Authenticator, 1Password…) o escribe la clave a mano.';

  @override
  String get acct2faManualKey => 'Clave de configuración';

  @override
  String get acct2faCodeLabel => 'Código de 6 dígitos';

  @override
  String get acct2faConfirm => 'Confirmar y activar';

  @override
  String get acct2faVerify => 'Verificar';

  @override
  String get acct2faSetupTitle => 'Configura la verificación en dos pasos';

  @override
  String get acct2faRequiredByOrg =>
      'Tu organización exige la verificación en dos pasos. Configúrala para terminar de iniciar sesión.';

  @override
  String get acct2faEnterCode =>
      'Introduce el código de tu app de autenticación.';

  @override
  String get acct2faEnterRecovery =>
      'Introduce uno de tus códigos de recuperación. Cada código sirve una vez.';

  @override
  String get acct2faUseRecovery => 'Usar un código de recuperación';

  @override
  String get acct2faUseApp => 'Usar la app de autenticación';

  @override
  String get acct2faExpired =>
      'Este paso de inicio de sesión ha caducado. Vuelve a empezar.';

  @override
  String get acctRecoveryCodeLabel => 'Código de recuperación';

  @override
  String get acctRecoveryTitle => 'Códigos de recuperación';

  @override
  String get acctRecoveryIntro =>
      'Guarda estos códigos en un lugar seguro. Cada uno te permite entrar una vez si pierdes el teléfono. No se volverán a mostrar.';

  @override
  String get acctRecoverySaved => 'He guardado mis códigos';

  @override
  String get acctRecoveryRegenerate => 'Nuevos códigos de recuperación';

  @override
  String acctRecoveryRemaining(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Quedan $count códigos de recuperación',
      one: 'Queda 1 código de recuperación',
    );
    return '$_temp0';
  }

  @override
  String get acctCodeOrRecovery => 'Código de la app o de recuperación';

  @override
  String get acctUsePasswordInstead => 'Usar mi contraseña';

  @override
  String get acctUseCodeInstead => 'Usar un código';

  @override
  String get acctSessionsTitle => 'Dónde has iniciado sesión';

  @override
  String get acctSessionsBlurb =>
      'Cierra la sesión en los dispositivos que no reconozcas.';

  @override
  String get acctSignOut => 'Cerrar sesión';

  @override
  String get acctSignOutSession => '¿Cerrar esta sesión?';

  @override
  String get acctSignOutOthers => 'Cerrar las demás sesiones';

  @override
  String get acctSignOutOthersBody =>
      'Todos los demás dispositivos se cerrarán en su próxima petición. Este seguirá conectado.';

  @override
  String get acctThisSession => 'Este dispositivo';

  @override
  String get acctUnknownDevice => 'Dispositivo desconocido';

  @override
  String get acctMethodPassword => 'Contraseña';

  @override
  String get acctMethodOtp => 'Código por correo';

  @override
  String get acctMethodGoogle => 'Google';

  @override
  String get acctMethodTelegram => 'Telegram';

  @override
  String get acctMethodSsoOidc => 'SSO (OIDC)';

  @override
  String get acctMethodSsoSaml => 'SSO (SAML)';

  @override
  String get acctMethodSignup => 'Registro';

  @override
  String get acctMethodOther => 'Otro';

  @override
  String get acctErrInvalidCode =>
      'Ese código no es correcto. Inténtalo de nuevo.';

  @override
  String get acctErr2faLocked =>
      'Demasiados códigos erróneos. Espera 15 minutos e inténtalo de nuevo.';

  @override
  String get acctErrInvalidPassword => 'Tu contraseña actual no es correcta.';

  @override
  String get loginSsoTitle => 'Inicia sesión con tu organización';

  @override
  String get loginSsoBlurb =>
      'Escribe tu correo de trabajo. Te llevaremos a la página de inicio de sesión de tu organización.';

  @override
  String get loginSsoRequired =>
      'Tu organización exige el inicio de sesión único. Continúa con la cuenta de tu organización.';

  @override
  String get loginSsoContinue => 'Continuar con tu organización';

  @override
  String loginSsoOpened(String name) {
    return 'Termina de iniciar sesión en $name en tu navegador. Volverás aquí automáticamente.';
  }

  @override
  String get loginSsoNotUsed =>
      'La organización de este correo no usa inicio de sesión único.';

  @override
  String get loginSsoUsePassword => 'Iniciar sesión con contraseña';

  @override
  String get loginSsoBrowserFailed => 'No se pudo abrir el navegador.';

  @override
  String get loginSsoSigningIn => 'Iniciando sesión…';

  @override
  String get loginSsoFailed => 'No se completó el inicio de sesión';

  @override
  String get loginSsoTryAgain => 'Intentar de nuevo';

  @override
  String get loginSsoErrDomain =>
      'El dominio de tu correo no está verificado para esta organización.';

  @override
  String get loginSsoErrNotProvisioned =>
      'Aún no tienes cuenta en esta organización. Pide a un administrador que te añada.';

  @override
  String get loginSsoErrInactive =>
      'Tu acceso a esta organización está desactivado.';

  @override
  String get loginSsoErrDisabled =>
      'El inicio de sesión único está desactivado para esta organización.';

  @override
  String get loginSsoErrExpired =>
      'El inicio de sesión tardó demasiado. Vuelve a empezar.';

  @override
  String get loginSsoErrGeneric =>
      'Tu proveedor de identidad rechazó el inicio de sesión.';

  @override
  String get admTitle => 'Administración';

  @override
  String get admAdminOnly =>
      'Solo los administradores pueden abrir la consola de administración.';

  @override
  String get admSectionMembers => 'Miembros';

  @override
  String get admSectionMembersBlurb =>
      'Roles, estado, última actividad, invitaciones';

  @override
  String get admSectionTeams => 'Equipos';

  @override
  String get admSectionTeamsBlurb =>
      'Crea equipos y gestiona miembros y responsables';

  @override
  String get admSectionSecurity => 'Seguridad';

  @override
  String get admSectionSecurityBlurb =>
      'Política de dos pasos, lista de IP permitidas, sesiones';

  @override
  String get admSectionSso => 'Inicio de sesión único';

  @override
  String get admSectionSsoBlurb =>
      'OIDC / SAML, dominios, aprovisionamiento, SCIM';

  @override
  String get admSectionAudit => 'Registro de auditoría';

  @override
  String get admSectionAuditBlurb => 'Quién hizo qué, cuándo y desde dónde';

  @override
  String get admSectionApi => 'Tokens de API';

  @override
  String get admSectionApiBlurb =>
      'Tokens personales y de cuenta para integraciones';

  @override
  String get admSectionWebhooks => 'Webhooks';

  @override
  String get admSectionWebhooksBlurb => 'Envía eventos a otros sistemas';

  @override
  String get admSectionData => 'Importar y exportar';

  @override
  String admSectionDataBlurb(String board) {
    return 'Importa datos, exporta un $board a Excel, almacenamiento';
  }

  @override
  String get admAdd => 'Añadir';

  @override
  String get admCreate => 'Crear';

  @override
  String get admNext => 'Siguiente';

  @override
  String get admBack => 'Atrás';

  @override
  String get admRename => 'Cambiar nombre';

  @override
  String get admRevoke => 'Revocar';

  @override
  String get admRefresh => 'Actualizar';

  @override
  String get admDownload => 'Descargar';

  @override
  String get admTurnOn => 'Activar';

  @override
  String get admLoadMore => 'Cargar más';

  @override
  String get admCopied => 'Copiado';

  @override
  String get admSecret => 'Secreto';

  @override
  String get admSecretShownOnce =>
      'Cópialo ahora: solo se muestra una vez y no se puede recuperar.';

  @override
  String get admSecretSaved => 'Ya lo he copiado';

  @override
  String admFileSaved(String name) {
    return '$name guardado';
  }

  @override
  String get admFileCopied => 'Copiado al portapapeles';

  @override
  String get admStatusActive => 'Activo';

  @override
  String get adm2faOn => '2FA';

  @override
  String get admNeverActive => 'nunca';

  @override
  String get admNeverUsed => 'Nunca usado';

  @override
  String admLastActive(String when) {
    return 'Última actividad $when';
  }

  @override
  String admDays(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count días',
      one: '1 día',
    );
    return '$_temp0';
  }

  @override
  String admErrInvalidCidr(String list) {
    return 'No es una dirección IP ni un bloque CIDR válido: $list';
  }

  @override
  String admErrExcludesYou(String ip) {
    return 'Esta lista te dejaría fuera: tu dirección actual $ip no está incluida.';
  }

  @override
  String get admErrOidcDiscovery =>
      'No se pudo leer la configuración OpenID del emisor. Revisa la URL del emisor.';

  @override
  String get admErrSamlMetadata => 'No se pudieron leer los metadatos SAML.';

  @override
  String get admErrNoVerifiedDomain =>
      'Verifica al menos un dominio de correo antes de exigir SSO.';

  @override
  String get admErrTxtNotFound =>
      'Aún no se encuentra el registro TXT de DNS. Los cambios de DNS pueden tardar; inténtalo más tarde.';

  @override
  String get admErrDomainClaimed =>
      'Otra organización ya ha verificado este dominio.';

  @override
  String get admErrLastVerifiedDomain =>
      'Es el último dominio verificado mientras se exige SSO. Desactiva primero la exigencia.';

  @override
  String get admErrWebhookChallenge =>
      'La URL no respondió al desafío de verificación. Debe devolver el desafío en 10 segundos.';

  @override
  String get admErrInvalidUrl => 'Introduce una URL https válida.';

  @override
  String get admErrFeatureDisabled =>
      'Esta función está desactivada en tu organización.';

  @override
  String get admSearchMembers => 'Buscar miembros';

  @override
  String get admFilterAll => 'Todos';

  @override
  String get admFilterActive => 'Activos';

  @override
  String admFilterDeactivated(int count) {
    return 'Desactivados ($count)';
  }

  @override
  String get admRevokeSessions => 'Cerrar todas sus sesiones';

  @override
  String admRevokeSessionsTitle(String name) {
    return '¿Cerrar todas las sesiones de $name?';
  }

  @override
  String get admRevokeSessionsBody =>
      'Todos sus dispositivos saldrán de esta organización de inmediato. Podrá volver a iniciar sesión.';

  @override
  String admSessionsRevoked(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count sesiones cerradas',
      one: '1 sesión cerrada',
      zero: 'No hay sesiones que cerrar',
    );
    return '$_temp0';
  }

  @override
  String get admTeamCreate => 'Nuevo equipo';

  @override
  String get admTeamName => 'Nombre del equipo';

  @override
  String get admTeamDescription => 'Descripción';

  @override
  String admTeamCreated(String name) {
    return 'Equipo $name creado';
  }

  @override
  String get admTeamsEmpty => 'Aún no hay equipos.';

  @override
  String admTeamMemberCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count miembros',
      one: '1 miembro',
    );
    return '$_temp0';
  }

  @override
  String get admTeamOwner => 'Responsable';

  @override
  String get admTeamMember => 'Miembro';

  @override
  String get admTeamMakeOwner => 'Hacer responsable';

  @override
  String get admTeamMakeMember => 'Hacer miembro';

  @override
  String get admTeamAddMembers => 'Añadir miembros';

  @override
  String admTeamDeleteTitle(String name) {
    return '¿Eliminar $name?';
  }

  @override
  String admTeamDeleteBody(String board, String boardCap) {
    return 'Se eliminan el equipo y su acceso a cada $board. Sus miembros siguen en la organización.';
  }

  @override
  String get admNobodyToAdd => 'Todos ya están en este equipo.';

  @override
  String get admRequire2fa => 'Exigir la verificación en dos pasos';

  @override
  String get admRequire2faBlurb =>
      'Los inicios de sesión con contraseña necesitan un código de una app de autenticación.';

  @override
  String get admRequire2faNote =>
      'Los miembros sin 2FA la configurarán la próxima vez que inicien sesión con contraseña. Los inicios con SSO siguen a tu proveedor de identidad.';

  @override
  String get admRequire2faConfirm =>
      'Los miembros sin verificación en dos pasos tendrán que configurarla en su próximo inicio de sesión con contraseña.';

  @override
  String get admPasswordPolicy => 'Política de contraseñas';

  @override
  String get admPasswordPolicyBlurb =>
      'La define el operador del servidor; se aplica a cada contraseña nueva.';

  @override
  String admPasswordMinLength(int count) {
    return 'Al menos $count caracteres';
  }

  @override
  String admPasswordHistory(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'No se pueden reutilizar las últimas $count contraseñas',
      one: 'No se puede reutilizar la última contraseña',
      zero: 'Se pueden reutilizar contraseñas anteriores',
    );
    return '$_temp0';
  }

  @override
  String get admPasswordBreachOn =>
      'Se rechazan las contraseñas que aparecen en filtraciones conocidas';

  @override
  String get admPasswordBreachOff =>
      'La comprobación de contraseñas filtradas está desactivada';

  @override
  String get admIpAllowlist => 'Lista de IP permitidas';

  @override
  String get admIpAllowlistBlurb =>
      'Solo estas direcciones o bloques CIDR pueden usar la organización: inicio de sesión, apps, tokens de API y SCIM.';

  @override
  String get admIpAllowlistEmpty =>
      'Sin restricción: se permiten todas las direcciones.';

  @override
  String get admIpHint => '203.0.113.0/24 o 2001:db8::/32';

  @override
  String admYourIp(String ip) {
    return 'Tu dirección actual: $ip';
  }

  @override
  String get admAddMyIp => 'Añadir mi dirección';

  @override
  String get admOrgSessions => 'Sesiones activas';

  @override
  String get admOrgSessionsBlurb =>
      'Todos los dispositivos con sesión iniciada en esta organización.';

  @override
  String get admNoSessions => 'No hay sesiones activas.';

  @override
  String admRevokeOneBody(String name) {
    return '$name saldrá de este dispositivo de inmediato.';
  }

  @override
  String get admSsoConnection => 'Proveedor de identidad';

  @override
  String get admSsoConnectionBlurb =>
      'Permite iniciar sesión con las cuentas de tu organización (Microsoft Entra ID, Okta, Keycloak, Google Workspace…).';

  @override
  String get admSsoNotConfigured => 'Aún no está configurado.';

  @override
  String get admSsoEnabled => 'Activado';

  @override
  String get admSsoDisabled => 'Desactivado';

  @override
  String get admSsoEnforced => 'Obligatorio';

  @override
  String get admSsoSetUp => 'Configurar SSO';

  @override
  String get admSsoEdit => 'Editar conexión';

  @override
  String get admSsoRemove => 'Quitar conexión';

  @override
  String get admSsoRemoveBody =>
      'Las personas volverán a iniciar sesión con contraseña o código por correo.';

  @override
  String get admSsoSaved => 'Conexión SSO guardada';

  @override
  String get admSsoStepProtocol => 'Protocolo';

  @override
  String get admSsoStepIdp => 'Configura tu proveedor de identidad';

  @override
  String get admSsoStepDetails => 'Datos del proveedor de identidad';

  @override
  String get admSsoStepReview => 'Revisar y guardar';

  @override
  String get admSsoOidcBlurb =>
      'Recomendado para Entra ID, Okta, Keycloak y Google.';

  @override
  String get admSsoSamlBlurb =>
      'Para proveedores que solo usan SAML (ADFS, Shibboleth…).';

  @override
  String get admSsoIdpOidcIntro =>
      'Registra Dayflow como aplicación web en tu proveedor de identidad con esta URI de redirección:';

  @override
  String get admSsoIdpSamlIntro =>
      'Crea una aplicación SAML en tu proveedor de identidad con estos valores, o dale la URL de metadatos:';

  @override
  String get admSsoRedirectUri => 'URI de redirección';

  @override
  String get admSsoScopes => 'Ámbitos';

  @override
  String get admSsoSpEntityId => 'ID de entidad (Audience)';

  @override
  String get admSsoAcsUrl => 'URL del Assertion Consumer Service';

  @override
  String get admSsoSpMetadataUrl => 'Metadatos del proveedor de servicio';

  @override
  String get admSsoSamlAttributes =>
      'Envía el correo en el atributo email o mail (o como NameID con forma de correo) y firma las aserciones.';

  @override
  String get admSsoIssuer => 'URL del emisor';

  @override
  String get admSsoClientId => 'ID de cliente';

  @override
  String get admSsoClientSecret => 'Secreto de cliente';

  @override
  String get admSsoSecretKeep =>
      'Déjalo vacío para conservar el secreto guardado';

  @override
  String get admSsoOidcDiscoveryNote =>
      'El emisor se comprueba al guardar; el secreto se guarda cifrado y no se vuelve a mostrar.';

  @override
  String get admSsoMetadataUrl => 'URL de metadatos';

  @override
  String get admSsoMetadataXml => 'XML de metadatos';

  @override
  String get admSsoManual => 'Manual';

  @override
  String get admSsoIdpEntityId => 'ID de entidad del proveedor';

  @override
  String get admSsoIdpSsoUrl => 'URL de inicio de sesión único';

  @override
  String get admSsoCertificate => 'Certificado de firma (PEM)';

  @override
  String admSsoCertInfo(String subject, String date) {
    return 'Certificado $subject, válido hasta $date';
  }

  @override
  String get admSsoReviewNote =>
      'Al guardar se comprueba el proveedor. Nada cambia para los miembros hasta que SSO esté activado y su dominio verificado.';

  @override
  String get admSsoEnableNow => 'Inicio de sesión único activado';

  @override
  String get admSsoEnableNowBlurb =>
      'Las personas de dominios verificados pueden usar \"Continuar con tu organización\".';

  @override
  String get admSsoDomains => 'Dominios de correo';

  @override
  String get admSsoDomainsBlurb =>
      'Demuestra que el dominio es tuyo con un registro TXT de DNS. Solo los correos de dominios verificados entran con tu proveedor.';

  @override
  String get admSsoVerified => 'Verificado';

  @override
  String get admSsoPending => 'Sin verificar';

  @override
  String get admSsoTxtInstructions =>
      'Añade este registro TXT en tu proveedor de DNS y pulsa Verificar:';

  @override
  String get admSsoTxtName => 'Nombre (host)';

  @override
  String get admSsoTxtValue => 'Valor';

  @override
  String get admSsoVerify => 'Verificar';

  @override
  String admSsoDomainVerified(String domain) {
    return '$domain verificado';
  }

  @override
  String admSsoLastChecked(String when) {
    return 'Última comprobación $when';
  }

  @override
  String get admSsoAddDomain => 'Añadir un dominio';

  @override
  String admSsoRemoveDomain(String domain) {
    return '¿Quitar $domain?';
  }

  @override
  String get admSsoRemoveDomainBody =>
      'Las personas con este dominio ya no podrán entrar con tu proveedor de identidad.';

  @override
  String get admSsoOptions => 'Opciones de inicio de sesión';

  @override
  String get admSsoJit => 'Aprovisionamiento automático';

  @override
  String get admSsoJitBlurb =>
      'Crea la membresía la primera vez que alguien de un dominio verificado inicia sesión.';

  @override
  String get admSsoDefaultRole => 'Rol de las personas nuevas';

  @override
  String get admSsoEnforce => 'Exigir SSO';

  @override
  String get admSsoEnforceBlurb =>
      'Se rechazan las contraseñas, los códigos por correo y Telegram para esta organización.';

  @override
  String get admSsoEnforceNeeds => 'Activa SSO y verifica un dominio primero.';

  @override
  String get admSsoEnforceConfirmTitle => '¿Exigir el inicio de sesión único?';

  @override
  String get admSsoEnforceConfirmBody =>
      'Todos tendrán que entrar con tu proveedor de identidad. Si está mal configurado o caído, nadie podrá entrar. Prueba primero un inicio de sesión.';

  @override
  String get admSsoBreakGlass =>
      'Acceso de emergencia: un administrador aún puede entrar con un código de un solo uso enviado por correo si el proveedor falla. Cada acceso queda en el registro de auditoría (auth.login.break_glass).';

  @override
  String get admScim => 'Aprovisionamiento SCIM';

  @override
  String get admScimBlurb =>
      'Permite que tu proveedor cree, actualice y desactive miembros y equipos automáticamente.';

  @override
  String get admScimBaseUrl => 'URL base de SCIM';

  @override
  String admScimActive(String hint, String when) {
    return 'Token $hint activo · último uso $when';
  }

  @override
  String get admScimNone => 'Aún no hay token SCIM.';

  @override
  String get admScimCreate => 'Generar token';

  @override
  String get admScimRotate => 'Renovar token';

  @override
  String get admScimRotateBody =>
      'El token actual deja de funcionar de inmediato. Actualiza tu proveedor con el nuevo.';

  @override
  String get admScimTokenTitle => 'Token SCIM';

  @override
  String get admScimRevokeTitle => '¿Revocar el token SCIM?';

  @override
  String get admScimRevokeBody =>
      'El aprovisionamiento desde tu proveedor se detiene hasta que generes otro token.';

  @override
  String get admAuditActor => 'Quién';

  @override
  String get admAuditAnyone => 'Cualquiera';

  @override
  String get admAuditAction => 'Acción';

  @override
  String get admAuditPresets => 'Acciones habituales';

  @override
  String get admAuditFrom => 'Desde';

  @override
  String get admAuditTo => 'Hasta';

  @override
  String get admClearFilters => 'Quitar filtros';

  @override
  String get admExportCsv => 'Exportar CSV';

  @override
  String get admAuditEmpty => 'Ninguna entrada coincide con estos filtros.';

  @override
  String get admAuditTarget => 'Objetivo';

  @override
  String get admAuditIp => 'Dirección IP';

  @override
  String get admAuditDevice => 'Dispositivo';

  @override
  String get admAuditRequest => 'ID de petición';

  @override
  String admActorToken(String name) {
    return 'Token de API de $name';
  }

  @override
  String get admActorScim => 'Aprovisionamiento SCIM';

  @override
  String get admActorSystem => 'Sistema';

  @override
  String get admActorUnknown => 'Desconocido';

  @override
  String get admTokenCreate => 'Nuevo token';

  @override
  String get admTokenShowAll => 'Tokens de todos los miembros';

  @override
  String get admTokenIntro =>
      'Los tokens actúan como su creador y nunca superan sus permisos. Los ámbitos los limitan aún más.';

  @override
  String get admTokensEmpty => 'Aún no hay tokens de API.';

  @override
  String get admTokenPersonal => 'Personal';

  @override
  String get admTokenAccount => 'Cuenta';

  @override
  String get admTokenPersonalBlurb => 'Actúa como tú, con tu rol actual.';

  @override
  String get admTokenAccountBlurb =>
      'Para integraciones de toda la organización; deja de funcionar si dejas de ser administrador.';

  @override
  String get admTokenName => 'Nombre';

  @override
  String get admTokenNameHint => 'p. ej. Panel de informes';

  @override
  String get admTokenScopes => 'Ámbitos';

  @override
  String get admTokenExpiry => 'Caduca después de';

  @override
  String get admTokenNoExpiry => 'Sin caducidad';

  @override
  String admTokenCreated(String name) {
    return 'Token $name creado';
  }

  @override
  String admTokenExpires(String date) {
    return 'Caduca el $date';
  }

  @override
  String admTokenLastUsed(String when, String ip) {
    return 'Último uso $when desde $ip';
  }

  @override
  String get admTokenExpired => 'Caducado';

  @override
  String get admTokenRevoked => 'Revocado';

  @override
  String admTokenRevokeTitle(String name) {
    return '¿Revocar $name?';
  }

  @override
  String get admTokenRevokeBody =>
      'Las integraciones que usan este token dejan de funcionar de inmediato.';

  @override
  String get admWebhookCreate => 'Nuevo webhook';

  @override
  String get admWebhooksEmpty => 'Aún no hay webhooks.';

  @override
  String get admWebhookUrl => 'URL del endpoint';

  @override
  String get admWebhookChallengeNote =>
      'Primero enviamos un desafío; tu endpoint debe responder con el mismo valor.';

  @override
  String get admWebhookDescription => 'Descripción';

  @override
  String get admWebhookAccountWide => 'Toda la organización';

  @override
  String admWebhookBoard(String name) {
    return 'Solo $name';
  }

  @override
  String get admWebhookAllEvents => 'Todos los eventos';

  @override
  String admWebhookEventCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count eventos',
      one: '1 evento',
    );
    return '$_temp0';
  }

  @override
  String get admWebhookDisabled => 'Desactivado';

  @override
  String get admWebhookDisabledFailures =>
      'Desactivado automáticamente tras varios envíos fallidos.';

  @override
  String get admWebhookDisabledCreator =>
      'Desactivado porque su creador dejó la organización.';

  @override
  String get admWebhookDisabledManual => 'Desactivado por un administrador.';

  @override
  String get admWebhookReenable => 'Volver a activar';

  @override
  String get admWebhookReenabled => 'Webhook activado de nuevo';

  @override
  String admWebhookFailing(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count intentos fallidos seguidos',
      one: '1 intento fallido seguido',
    );
    return '$_temp0';
  }

  @override
  String get admWebhookSecretTitle => 'Secreto de firma';

  @override
  String get admWebhookSecretNote =>
      'Úsalo para verificar la cabecera Dayflow-Signature. Solo se muestra una vez.';

  @override
  String get admWebhookSendTest => 'Enviar evento de prueba';

  @override
  String admWebhookTestResult(String status, int ms) {
    return 'Prueba enviada: $status en $ms ms';
  }

  @override
  String get admWebhookRotate => 'Renovar secreto';

  @override
  String get admWebhookRotateBody =>
      'El secreto anterior deja de usarse en los nuevos envíos. Actualiza tu endpoint.';

  @override
  String get admWebhookDeleteTitle => '¿Eliminar este webhook?';

  @override
  String get admWebhookDeleteBody => 'No se enviarán más eventos a esta URL.';

  @override
  String get admWebhookDeliveries => 'Envíos recientes';

  @override
  String get admWebhookNoDeliveries => 'Aún no se ha enviado nada.';

  @override
  String get admWebhookTest => 'prueba';

  @override
  String get admWebhookRedeliver => 'Reenviar';

  @override
  String get admWebhookRedelivered => 'En cola para reenviar';

  @override
  String admLatency(int ms) {
    return '$ms ms';
  }

  @override
  String admAttempts(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count intentos',
      one: '1 intento',
    );
    return '$_temp0';
  }

  @override
  String get admImportTitle => 'Importar datos';

  @override
  String get admImportBlurb =>
      'CSV, Excel, CSV de Jira o una exportación de Excel de monday.com (hasta 20 MB y 50.000 filas).';

  @override
  String get admImportStepUpload => 'Subir';

  @override
  String get admImportStepMap => 'Asignar columnas';

  @override
  String get admImportStepConfirm => 'Confirmar';

  @override
  String get admImportStepRun => 'Importar';

  @override
  String get admImportFormats =>
      'El tipo de archivo se detecta solo; elige uno si la detección se equivoca.';

  @override
  String get admImportSource => 'Tipo de archivo';

  @override
  String get admImportSourceAuto => 'Detectar automáticamente';

  @override
  String get admImportChooseFile => 'Elegir archivo';

  @override
  String admImportDetected(String file, String source) {
    return '$file · $source';
  }

  @override
  String admImportNewBoard(String board) {
    return 'Nuevo $board';
  }

  @override
  String admImportExistingBoard(String board) {
    return '$board existente';
  }

  @override
  String admImportBoardName(String board) {
    return 'Nombre del $board';
  }

  @override
  String admImportDefaultWorkspace(String workspace, String workspaceCap) {
    return '$workspaceCap predeterminado';
  }

  @override
  String admImportNameColumn(String item) {
    return 'Columna del nombre del $item';
  }

  @override
  String admImportGroupColumn(String groups) {
    return 'Dividir en $groups según';
  }

  @override
  String get admImportNoGrouping => 'Sin agrupar';

  @override
  String get admImportColumns => 'Columnas';

  @override
  String admImportDetectedType(String type) {
    return 'Detectado: $type';
  }

  @override
  String admImportDateRate(int percent) {
    return '$percent% de fechas legibles';
  }

  @override
  String admImportPeopleRate(int percent) {
    return '$percent% coincide con miembros';
  }

  @override
  String admImportEmpty(int count) {
    return '$count vacías';
  }

  @override
  String get admImportMappedExisting =>
      'Va a la columna existente con este nombre.';

  @override
  String get admImportType => 'Tipo';

  @override
  String get admImportColumnTitle => 'Título de la columna';

  @override
  String admImportLabelValues(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count etiquetas',
      one: '1 etiqueta',
    );
    return '$_temp0';
  }

  @override
  String get admImportLabelHint =>
      'Renombra o combina etiquetas antes de importar (Done, Closed y Resolved se marcan como terminadas).';

  @override
  String admImportPeopleValues(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count personas',
      one: '1 persona',
    );
    return '$_temp0';
  }

  @override
  String get admImportPeopleHint =>
      'Asocia los nombres al correo de los miembros; los que no coincidan serán errores de fila.';

  @override
  String admImportIntoNew(String name, String board, String boardCap) {
    return 'En un $board nuevo: $name';
  }

  @override
  String admImportIntoExisting(String name) {
    return 'En $name';
  }

  @override
  String admImportSummary(int created, int skipped) {
    return '$created columnas importadas, $skipped omitidas.';
  }

  @override
  String admImportValuesRemapped(int count) {
    return '$count valores renombrados o asociados.';
  }

  @override
  String get admImportWorkflowNote =>
      'Se aplican las reglas del flujo: un estado que el flujo rechace será un error de fila.';

  @override
  String get admImportStart => 'Iniciar importación';

  @override
  String admImportProgress(int done, int total) {
    return '$done de $total filas';
  }

  @override
  String admImportDone(
    int itemCount,
    int subitemCount,
    String items,
    String itemsCap,
    String subitems,
    String subitemsCap,
  ) {
    return 'Importados $itemCount $items y $subitemCount $subitems';
  }

  @override
  String admImportFailed(String reason) {
    return 'Error: $reason';
  }

  @override
  String admImportRowErrors(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count errores de fila',
      one: '1 error de fila',
    );
    return '$_temp0';
  }

  @override
  String admImportRowError(int row, String message) {
    return 'Fila $row: $message';
  }

  @override
  String admImportCellError(int row, String column, String message) {
    return 'Fila $row, $column: $message';
  }

  @override
  String admImportOpenBoard(String board) {
    return 'Abrir $board';
  }

  @override
  String get admImportAnother => 'Importar otro archivo';

  @override
  String admExportTitle(String board) {
    return 'Exportar un $board a Excel';
  }

  @override
  String get admExportBlurb =>
      'Mismo formato que las exportaciones de monday.com, así se puede volver a importar. Los archivos se guardan 7 días.';

  @override
  String admExportIncludeUpdates(String updates) {
    return 'Incluir $updates';
  }

  @override
  String get admExportStart => 'Exportar a Excel';

  @override
  String get admExportRunning => 'Preparando el archivo…';

  @override
  String admExportReady(String file, String size) {
    return '$file ($size) está listo';
  }

  @override
  String get admStorageTitle => 'Almacenamiento';

  @override
  String get admStorageStored => 'Almacenado';

  @override
  String get admStorageFiles => 'Archivos';

  @override
  String get admStorageVersions => 'Versiones';

  @override
  String get admStorageAllVersions => 'Todas las versiones';

  @override
  String get admTypeText => 'Texto';

  @override
  String get admTypeLongText => 'Texto largo';

  @override
  String get admTypeNumber => 'Número';

  @override
  String get admTypeStatus => 'Estado';

  @override
  String get admTypeDropdown => 'Desplegable';

  @override
  String get admTypeTags => 'Etiquetas';

  @override
  String get admTypePeople => 'Personas';

  @override
  String get admTypeDate => 'Fecha';

  @override
  String get admTypeTimeline => 'Cronograma';

  @override
  String get admTypeCheckbox => 'Casilla';

  @override
  String get admTypeEmail => 'Correo';

  @override
  String get admTypePhone => 'Teléfono';

  @override
  String get admTypeLink => 'Enlace';

  @override
  String get admTypeLocation => 'Ubicación';

  @override
  String get admTypeRating => 'Valoración';

  @override
  String offlineBannerSince(String time) {
    return 'Sin conexión: mostrando datos guardados, última sincronización $time';
  }

  @override
  String get offlineBanner => 'Sin conexión: mostrando datos guardados';

  @override
  String syncPendingCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count cambios pendientes de sincronizar',
      one: '1 cambio pendiente de sincronizar',
    );
    return '$_temp0';
  }

  @override
  String syncFailedCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count cambios no se pudieron guardar',
      one: '1 cambio no se pudo guardar',
    );
    return '$_temp0';
  }

  @override
  String get syncStatusSynced => 'Todos los cambios guardados';

  @override
  String get syncStatusSyncing => 'Sincronizando…';

  @override
  String get syncStatusOffline => 'Sin conexión';

  @override
  String get syncStatusReview => 'Revisar';

  @override
  String get pendingChangesTitle => 'Cambios pendientes';

  @override
  String get pendingChangesEmpty => 'Todo está sincronizado.';

  @override
  String get pendingChangesHint =>
      'Los cambios hechos sin conexión se guardan en este dispositivo y se envían en orden cuando vuelvas a estar en línea.';

  @override
  String get pendingChangesSyncNow => 'Sincronizar ahora';

  @override
  String get pendingChangesRetry => 'Reintentar';

  @override
  String get pendingChangesKeepMine => 'Conservar el mío';

  @override
  String get pendingChangesDiscard => 'Descartar';

  @override
  String get pendingChangesWaiting => 'Pendiente de sincronizar';

  @override
  String get pendingChangesSending => 'Enviando…';

  @override
  String pendingChangesFailed(String reason) {
    return 'No guardado: $reason';
  }

  @override
  String get pendingChangesConflictHint =>
      'Otra persona lo cambió antes. «Conservar el mío» sobrescribe su cambio; «Descartar» muestra el suyo.';

  @override
  String get outboxKindCell => 'Edición de celda';

  @override
  String outboxKindItemCreate(String item) {
    return 'Nuevo $item';
  }

  @override
  String get outboxKindItemRename => 'Cambio de nombre';

  @override
  String get outboxKindItemMove => 'Movimiento';

  @override
  String outboxKindUpdate(String update, String updateCap) {
    return '$updateCap';
  }

  @override
  String get outboxKindApproval => 'Aprobación';

  @override
  String get outboxKindUpload => 'Subida de archivo';

  @override
  String get outboxKindOther => 'Cambio';

  @override
  String get offlineSavedToast =>
      'Guardado en este dispositivo: se sincronizará cuando vuelvas a estar en línea';

  @override
  String get pendingSyncMarkPending => 'Pendiente de sincronizar';

  @override
  String get pendingSyncMarkFailed => 'No guardado: abre Cambios pendientes';

  @override
  String wsNew(Object noun) {
    return 'Nuevo $noun';
  }

  @override
  String wsCreateTitle(Object noun) {
    return 'Crear $noun';
  }

  @override
  String get wsNameLabel => 'Nombre';

  @override
  String get wsDescriptionLabel => 'Descripción (opcional)';

  @override
  String get wsKindOpen => 'Abierto';

  @override
  String wsKindOpenBlurb(Object boards) {
    return 'Todos en la cuenta pueden encontrarlo, junto con sus $boards.';
  }

  @override
  String get wsKindClosed => 'Cerrado';

  @override
  String wsKindClosedBlurb(Object boards) {
    return 'Solo sus miembros lo ven, junto con sus $boards principales. Los $boards privados y compartibles conservan sus propios miembros.';
  }

  @override
  String wsClosedBadge(Object noun) {
    return '$noun cerrado';
  }

  @override
  String wsNotMemberHint(Object boards, Object noun) {
    return 'Ves este $noun porque te añadieron a algunos de sus $boards.';
  }

  @override
  String wsMenuOptions(Object noun) {
    return 'Opciones de $noun';
  }

  @override
  String get wsMenuNewFolder => 'Nueva carpeta';

  @override
  String get wsMenuSettings => 'Renombrar y ajustes';

  @override
  String get wsMenuMembers => 'Miembros';

  @override
  String wsMenuDelete(Object noun) {
    return 'Eliminar $noun';
  }

  @override
  String wsSettingsTitle(Object noun) {
    return 'Ajustes de $noun';
  }

  @override
  String wsDeleteTitle(Object name) {
    return '¿Eliminar $name?';
  }

  @override
  String wsDeleteBody(Object noun) {
    return 'Se eliminarán el $noun y sus carpetas. No se puede deshacer.';
  }

  @override
  String wsDeleteHasBoards(int count, Object many, Object one) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Aún contiene $count $many. Elige adónde moverlos:',
      one: 'Aún contiene 1 $one. Elige adónde moverlo:',
    );
    return '$_temp0';
  }

  @override
  String wsDeleteMoveTo(Object boards) {
    return 'Mover $boards a';
  }

  @override
  String wsDeleteNoTarget(Object boards, Object noun) {
    return 'Crea antes otro $noun para que sus $boards tengan adónde ir.';
  }

  @override
  String wsDeleted(Object name) {
    return '$name eliminado';
  }

  @override
  String wsMembersTitle(Object name) {
    return 'Miembros de $name';
  }

  @override
  String get wsMembersAdd => 'Añadir miembros';

  @override
  String get wsMembersEmpty => 'Aún no hay miembros';

  @override
  String get wsEveryoneAdded => 'Todos ya son miembros';

  @override
  String get wsAddAs => 'Añadir como';

  @override
  String get wsRoleOwner => 'Propietario';

  @override
  String get wsRoleMember => 'Miembro';

  @override
  String get wsMakeOwner => 'Hacer propietario';

  @override
  String get wsMakeMember => 'Hacer miembro';

  @override
  String wsRemoveMember(Object noun) {
    return 'Quitar del $noun';
  }

  @override
  String wsLeave(Object noun) {
    return 'Salir del $noun';
  }

  @override
  String wsYouSuffix(Object name) {
    return '$name (tú)';
  }

  @override
  String get wsFolderNew => 'Nueva carpeta';

  @override
  String get wsFolderNewSub => 'Nueva subcarpeta';

  @override
  String get wsFolderRename => 'Renombrar carpeta';

  @override
  String get wsFolderDelete => 'Eliminar carpeta';

  @override
  String wsFolderDeleteTitle(Object name) {
    return '¿Eliminar $name?';
  }

  @override
  String wsFolderDeleteBody(Object boards) {
    return 'Sus $boards y subcarpetas subirán un nivel.';
  }

  @override
  String get wsFolderName => 'Nombre de la carpeta';

  @override
  String get wsFolderOptions => 'Opciones de carpeta';

  @override
  String get wsFolderEmpty => 'Carpeta vacía';

  @override
  String get wsTopLevel => 'Nivel superior';

  @override
  String wsBoardOptions(Object noun) {
    return 'Opciones de $noun';
  }

  @override
  String get wsMoveBoardMenu => 'Mover a…';

  @override
  String wsMoveBoardTitle(Object name) {
    return 'Mover $name';
  }

  @override
  String wsMoveBoardHint(Object noun) {
    return 'Elige un $noun y, si quieres, una carpeta.';
  }

  @override
  String get wsMoveBoardSubmit => 'Mover';

  @override
  String get wsMoveBoardCurrent => 'Ubicación actual';

  @override
  String wsMovedToast(Object name) {
    return '$name movido';
  }

  @override
  String get colTypeDependency => 'Dependencia';

  @override
  String get boardColumnTypeDependency => 'dependencia';

  @override
  String colTypeConnectBoards(String boards, String boardsCap) {
    return 'Conectar $boards';
  }

  @override
  String boardColumnTypeConnectBoards(String boards, String boardsCap) {
    return 'conectar $boards';
  }

  @override
  String get colTypeMirror => 'Espejo';

  @override
  String get boardColumnTypeMirror => 'espejo';

  @override
  String get colTypeFormula => 'Fórmula';

  @override
  String get boardColumnTypeFormula => 'fórmula';

  @override
  String get colTypeTimeTracking => 'Control de tiempo';

  @override
  String get boardColumnTypeTimeTracking => 'control de tiempo';

  @override
  String get colTypeProgress => 'Progreso';

  @override
  String get boardColumnTypeProgress => 'progreso';

  @override
  String colSettingsFooterHintTimeTracking(String group, String groupCap) {
    return 'Tiempo total bajo cada $group';
  }

  @override
  String colSettingsFooterHintProgress(String group, String groupCap) {
    return 'Progreso medio bajo cada $group';
  }

  @override
  String colSettingsFooterHintFormula(String group, String groupCap) {
    return 'Suma de los resultados numéricos bajo cada $group';
  }

  @override
  String colSettingsFooterHintMirror(String group, String groupCap) {
    return 'Suma de los números reflejados bajo cada $group';
  }

  @override
  String get dependencyColBlockedBy => 'Bloqueado por';

  @override
  String dependencyColConflicts(int count, String item) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count bloqueadores terminan después de que empiece este $item',
      one: '1 bloqueador termina después de que empiece este $item',
    );
    return '$_temp0';
  }

  @override
  String get dependencyColMode => 'Modo';

  @override
  String get dependencyColModeNone => 'Sin restricciones';

  @override
  String get dependencyColModeNoneHint =>
      'Solo vínculos; las fechas nunca se comprueban.';

  @override
  String get dependencyColModeFlexible => 'Flexible';

  @override
  String get dependencyColModeFlexibleHint =>
      'Los conflictos se señalan, no se rechaza nada.';

  @override
  String get dependencyColModeStrict => 'Estricto';

  @override
  String dependencyColModeStrictHint(String items, String itemsCap) {
    return 'Los $items no pueden empezar antes de que terminen sus bloqueadores y se desplazan cuando un bloqueador se mueve.';
  }

  @override
  String get dependencyColDateColumn => 'Columna de fecha';

  @override
  String get dependencyColDateAuto => 'Primera columna de cronograma o fecha';

  @override
  String dependencyColPickTitle(String item) {
    return 'Bloqueadores de $item';
  }

  @override
  String connectColBoards(String boards, String boardsCap) {
    return '$boardsCap conectados';
  }

  @override
  String connectColBoardsHint(
    String boards,
    String boardsCap,
    String items,
    String itemsCap,
  ) {
    return 'Elige hasta 10 $boards cuyos $items se puedan vincular.';
  }

  @override
  String get connectColTwoWay => 'Conexión bidireccional';

  @override
  String connectColTwoWayHint(String board, String boardCap) {
    return 'Añade una columna equivalente en el $board conectado para que los vínculos se vean en ambos lados.';
  }

  @override
  String connectColPaired(String board, String boardCap) {
    return 'Emparejada con una columna del $board conectado';
  }

  @override
  String connectColAllowMultiple(String items, String itemsCap) {
    return 'Permitir vincular varios $items';
  }

  @override
  String connectColRestricted(int count) {
    return '$count restringidos';
  }

  @override
  String connectColNoBoards(String boards, String boardsCap) {
    return 'Primero elige los $boards conectados en la configuración de la columna.';
  }

  @override
  String connectColSearchHint(String items, String itemsCap) {
    return 'Buscar $items';
  }

  @override
  String connectColNoResults(String items, String itemsCap) {
    return 'No hay $items que coincidan';
  }

  @override
  String connectColItems(int count, String item, String items) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count $items',
      one: '1 $item',
    );
    return '$_temp0';
  }

  @override
  String get mirrorColConnectColumn => 'Columna de conexión';

  @override
  String mirrorColNoConnect(
    String boards,
    String boardsCap,
    String board,
    String boardCap,
  ) {
    return 'Primero añade una columna Conectar $boards a este $board.';
  }

  @override
  String mirrorColTarget(String board) {
    return 'Columna en $board';
  }

  @override
  String get mirrorColAggregation => 'Mostrar como';

  @override
  String get mirrorColAggSum => 'Suma';

  @override
  String get mirrorColAggAvg => 'Promedio';

  @override
  String get mirrorColAggMin => 'Mínimo';

  @override
  String get mirrorColAggMax => 'Máximo';

  @override
  String get mirrorColAggCount => 'Recuento';

  @override
  String get mirrorColAggList => 'Etiquetas';

  @override
  String get mirrorColAggBattery => 'Batería';

  @override
  String get mirrorColAggEarliest => 'Más temprana';

  @override
  String get mirrorColAggLatest => 'Más tardía';

  @override
  String get mirrorColAggRange => 'Rango';

  @override
  String get mirrorColAggUnion => 'Todos';

  @override
  String get mirrorColAggJoin => 'Texto unido';

  @override
  String mirrorColDone(int done, int total) {
    return '$done/$total hechos';
  }

  @override
  String get formulaColEditorTitle => 'Fórmula';

  @override
  String formulaColHint(String example) {
    return 'p. ej. $example';
  }

  @override
  String formulaColValid(String type) {
    return 'Válida · resultado: $type';
  }

  @override
  String get formulaColChecking => 'Comprobando…';

  @override
  String get formulaColFunctions => 'Funciones';

  @override
  String get formulaColColumns => 'Columnas';

  @override
  String formulaColColumnsHint(String brace) {
    return 'Escribe $brace para hacer referencia a una columna.';
  }

  @override
  String get formulaColEmpty => 'Fórmula vacía: la columna queda en blanco.';

  @override
  String get formulaColResultNumber => 'número';

  @override
  String get formulaColResultText => 'texto';

  @override
  String get formulaColResultBoolean => 'verdadero/falso';

  @override
  String get formulaColResultDate => 'fecha';

  @override
  String get formulaColResultAny => 'mixto';

  @override
  String get timeTrackStart => 'Iniciar temporizador';

  @override
  String get timeTrackStop => 'Detener temporizador';

  @override
  String get timeTrackAddManual => 'Añadir tiempo';

  @override
  String get timeTrackManualTitle => 'Añadir tiempo manualmente';

  @override
  String get timeTrackEditTitle => 'Editar registro de tiempo';

  @override
  String get timeTrackHours => 'Horas';

  @override
  String get timeTrackMinutes => 'Minutos';

  @override
  String get timeTrackNote => 'Nota';

  @override
  String get timeTrackDate => 'Fecha';

  @override
  String get timeTrackEntries => 'Registros';

  @override
  String get timeTrackNoEntries => 'Aún no se ha registrado tiempo';

  @override
  String get timeTrackRunning => 'En curso';

  @override
  String get timeTrackTotal => 'Total';

  @override
  String get timeTrackManual => 'Manual';

  @override
  String get timeTrackDeleteConfirm => '¿Eliminar este registro de tiempo?';

  @override
  String get timeTrackInvalidDuration =>
      'Introduce una duración mayor que cero';

  @override
  String timeTrackOthersRunning(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count temporizadores en curso',
      one: '1 temporizador en curso',
    );
    return '$_temp0';
  }

  @override
  String get progressColColumns => 'Columnas de estado';

  @override
  String get progressColColumnsHint =>
      'Una columna cuenta como completada cuando su etiqueta está marcada como hecha. Los pesos fijan cuánto cuenta cada una.';

  @override
  String get progressColWeight => 'Peso';

  @override
  String get progressColNoStatus => 'Primero añade una columna de estado.';

  @override
  String get linksTitle => 'Vínculos';

  @override
  String get linksAdd => 'Añadir vínculo';

  @override
  String get linksEmpty =>
      'Aún no hay vínculos. Vincula bloqueos, trabajo relacionado, duplicados o un elemento padre.';

  @override
  String get linksTypeBlocks => 'Bloquea a';

  @override
  String get linksTypeBlockedBy => 'Bloqueado por';

  @override
  String get linksTypeRelates => 'Relacionado con';

  @override
  String get linksTypeDuplicates => 'Duplica a';

  @override
  String get linksTypeDuplicatedBy => 'Duplicado por';

  @override
  String get linksTypeClones => 'Clona a';

  @override
  String get linksTypeClonedBy => 'Clonado por';

  @override
  String get linksTypeParent => 'Padre';

  @override
  String get linksTypeChild => 'Hijo';

  @override
  String get linksTypeChildren => 'Hijos';

  @override
  String linksRestricted(String item, String itemCap) {
    return '$itemCap restringido';
  }

  @override
  String linksRestrictedHint(String board, String boardCap) {
    return 'En un $board que no puedes ver';
  }

  @override
  String linksChildProgress(int done, int total) {
    return '$done de $total hijos terminados';
  }

  @override
  String get linksRemove => 'Quitar vínculo';

  @override
  String get linksRemoved => 'Vínculo quitado';

  @override
  String get linksAdded => 'Vínculo añadido';

  @override
  String get linksType => 'Tipo de vínculo';

  @override
  String linksSearchHint(String boards, String boardsCap) {
    return 'Buscar en los $boards que puedes ver';
  }

  @override
  String linksNoResults(String items, String itemsCap) {
    return 'No hay $items que coincidan';
  }

  @override
  String get linksLoadFailed => 'No se pudieron cargar los vínculos';

  @override
  String get errLinkCycle => 'Ese vínculo crearía un ciclo';

  @override
  String errLinkMaxDepth(int max) {
    return 'Una jerarquía puede tener como máximo $max niveles';
  }

  @override
  String errLinkHasParent(String item, String itemCap) {
    return 'Ese $item ya tiene un padre. Quítalo primero.';
  }

  @override
  String errLinkDuplicate(String items, String itemsCap) {
    return 'Estos $items ya están vinculados así';
  }

  @override
  String get permMenu => 'Permisos';

  @override
  String permTitle(String board, String boardCap) {
    return 'Permisos del $board';
  }

  @override
  String get permIntro =>
      'Elige qué pueden cambiar los miembros. Los propietarios y administradores siempre pueden editarlo todo.';

  @override
  String get permModeEditEverything => 'Editar todo';

  @override
  String permModeEditEverythingBody(
    String items,
    String itemsCap,
    String groups,
    String groupsCap,
    String board,
    String boardCap,
  ) {
    return 'Los miembros editan $items, columnas, $groups, vistas y la configuración del $board.';
  }

  @override
  String get permModeEditContent => 'Editar contenido';

  @override
  String permModeEditContentBody(
    String items,
    String itemsCap,
    String groups,
    String groupsCap,
    String board,
    String boardCap,
  ) {
    return 'Los miembros añaden y editan $items. Solo los propietarios cambian columnas, $groups, vistas y la configuración del $board.';
  }

  @override
  String get permModeAssigned => 'Editar filas asignadas';

  @override
  String get permModeAssignedBody =>
      'Los miembros solo editan las filas asignadas a ellos o a su equipo. Solo los propietarios añaden filas o cambian la estructura.';

  @override
  String get permModeViewOnly => 'Solo lectura';

  @override
  String permModeViewOnlyBody(String updates, String updatesCap) {
    return 'Solo editan los propietarios. Los miembros pueden leer y publicar $updates.';
  }

  @override
  String get permAssignedColumn => 'Asignado mediante';

  @override
  String get permAssignedAnyPeople => 'Cualquier columna de Personas';

  @override
  String get permAssignedNoPeople =>
      'Añade una columna de Personas para poder asignar filas.';

  @override
  String get permSaved => 'Permisos actualizados';

  @override
  String permBannerViewOnly(String board, String boardCap) {
    return 'Este $board es de solo lectura. Solo los propietarios pueden hacer cambios.';
  }

  @override
  String permBannerContent(
    String items,
    String itemsCap,
    String groups,
    String groupsCap,
  ) {
    return 'Puedes editar $items. Solo los propietarios cambian columnas, $groups y vistas.';
  }

  @override
  String get permBannerAssigned =>
      'Puedes editar las filas asignadas a ti o a tu equipo.';

  @override
  String get permColumnMenu => 'Permisos de columna';

  @override
  String permColumnTitle(String column) {
    return 'Permisos de $column';
  }

  @override
  String get permColumnEdit => 'Quién puede editar';

  @override
  String get permColumnView => 'Quién puede ver';

  @override
  String permEveryone(String board, String boardCap) {
    return 'Todos en el $board';
  }

  @override
  String get permOnlySelected => 'Solo personas y equipos seleccionados';

  @override
  String permColumnHint(String board, String boardCap) {
    return 'Los propietarios del $board y los administradores nunca tienen restricciones.';
  }

  @override
  String permColumnViewHint(String board, String boardCap) {
    return 'Quien no puede ver esta columna no recibe sus valores en ningún sitio: $board, búsqueda, exportaciones ni notificaciones.';
  }

  @override
  String get permTeams => 'Equipos';

  @override
  String get permPeople => 'Personas';

  @override
  String get permNoTeams => 'Aún no hay equipos';

  @override
  String get permRestricted => 'Restringida';

  @override
  String get permColumnSaved => 'Permisos de columna actualizados';

  @override
  String get permPickSomeone => 'Elige al menos una persona o un equipo';

  @override
  String get boardTeamsTitle => 'Equipos';

  @override
  String get boardTeamsAdd => 'Añadir equipo';

  @override
  String boardTeamsAddTitle(String board, String boardCap) {
    return 'Añadir un equipo a este $board';
  }

  @override
  String get boardTeamsRoleHint =>
      'Todos los miembros del equipo reciben este rol, o el suyo si es superior.';

  @override
  String get boardTeamsYours => 'Tu equipo';

  @override
  String get boardTeamsRemove => 'Quitar equipo';

  @override
  String boardTeamsAllAdded(String board, String boardCap) {
    return 'Todos los equipos ya están en este $board';
  }

  @override
  String get colTypeGeo => 'Geografía';

  @override
  String get boardColumnTypeGeo => 'geografía';

  @override
  String geoSummaryPoint(String lat, String lng) {
    return 'Punto $lat, $lng';
  }

  @override
  String geoSummaryLine(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Línea · $count puntos',
      one: 'Línea · 1 punto',
    );
    return '$_temp0';
  }

  @override
  String geoSummaryPolygon(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Polígono · $count puntos',
      one: 'Polígono · 1 punto',
    );
    return '$_temp0';
  }

  @override
  String geoSummaryShapes(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count formas',
      one: '1 forma',
    );
    return '$_temp0';
  }

  @override
  String get geoModePoint => 'Punto';

  @override
  String get geoModeLine => 'Línea';

  @override
  String get geoModePolygon => 'Polígono';

  @override
  String get geoHintPoint => 'Toca el mapa para colocar el punto';

  @override
  String get geoHintPointMove => 'Toca en otro lugar para mover el punto';

  @override
  String geoHintLine(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count puntos',
      one: '1 punto · añade al menos uno más',
      zero: 'Toca el mapa para añadir puntos (al menos 2)',
    );
    return '$_temp0';
  }

  @override
  String geoHintPolygon(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count vértices · la forma se cierra al guardar',
      two: '2 vértices · añade al menos uno más',
      one: '1 vértice · añade al menos 2 más',
      zero: 'Toca el mapa para añadir vértices (al menos 3)',
    );
    return '$_temp0';
  }

  @override
  String get geoUndo => 'Deshacer el último punto';

  @override
  String get geoLabel => 'Etiqueta';

  @override
  String get geoLabelHint => 'Opcional, p. ej. Sitio A';

  @override
  String get boardViewTypeMap => 'Mapa';

  @override
  String get boardViewTypeForm => 'Formulario';

  @override
  String mapNoGeoColumns(String board, String boardCap) {
    return 'Añade una columna de Geografía (o una Ubicación con coordenadas) para ver este $board en un mapa.';
  }

  @override
  String get mapAddGeoColumn => 'Añadir columna de Geografía';

  @override
  String get mapColorBy => 'Colorear por';

  @override
  String mapColorByColumn(String column) {
    return 'Color: $column';
  }

  @override
  String mapFitToItems(String items) {
    return 'Encuadrar $items';
  }

  @override
  String get mapWmsOverlay => 'Capa WMS';

  @override
  String get mapDrawOnItem => 'Dibujar una ubicación';

  @override
  String get mapDrawPickColumn => '¿Qué columna?';

  @override
  String mapDrawPickItem(String item) {
    return '¿Qué $item?';
  }

  @override
  String get mapDrawWithoutGeometry => 'Aún no están en el mapa';

  @override
  String get mapDrawWithGeometry => 'Ya están en el mapa';

  @override
  String mapNothingPlaced(String items) {
    return 'Todavía no hay $items con ubicación en esta vista';
  }

  @override
  String get formSaved => 'Formulario guardado';

  @override
  String get formAccepting => 'Acepta respuestas';

  @override
  String get formClosed => 'Cerrado';

  @override
  String formResponses(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count respuestas',
      one: '1 respuesta',
      zero: 'Aún no hay respuestas',
    );
    return '$_temp0';
  }

  @override
  String formLastResponse(String date) {
    return 'Última respuesta: $date';
  }

  @override
  String get formShare => 'Compartir';

  @override
  String get formPreview => 'Vista previa';

  @override
  String get formSectionForm => 'Formulario';

  @override
  String get formTitle => 'Título';

  @override
  String get formDescription => 'Descripción';

  @override
  String get formThankYou => 'Mensaje de agradecimiento';

  @override
  String get formThankYouHint => 'Se muestra después del envío';

  @override
  String get formTargetGroup => 'Añadir las respuestas a';

  @override
  String formFirstGroup(String group) {
    return 'Predeterminado: $group inicial';
  }

  @override
  String get formQuestions => 'Preguntas';

  @override
  String get formNoQuestions =>
      'Aún no hay preguntas. Añade los campos que se deben rellenar.';

  @override
  String get formAddQuestion => 'Añadir pregunta';

  @override
  String get formNoMoreFields =>
      'Todos los campos disponibles ya son preguntas';

  @override
  String get formQuestionLabel => 'Pregunta';

  @override
  String get formQuestionHelp => 'Texto de ayuda';

  @override
  String get formRequired => 'Obligatoria';

  @override
  String get formSectionSettings => 'Ajustes';

  @override
  String get formAcceptResponses => 'Aceptar respuestas';

  @override
  String get formCloseDate => 'Cerrar el';

  @override
  String get formNoCloseDate => 'Sin fecha de cierre';

  @override
  String get formRequireSignIn => 'Requerir inicio de sesión';

  @override
  String get formRequireSignInHint =>
      'Solo los miembros de la organización pueden responder';

  @override
  String get formAllowFiles => 'Permitir subir archivos';

  @override
  String formAllowFilesHint(int mb) {
    return 'Hasta $mb MB por archivo';
  }

  @override
  String get formShareTitle => 'Compartir el formulario';

  @override
  String get formShareHint =>
      'Cualquiera con el enlace puede responder desde un navegador, sin la app.';

  @override
  String get formLinkCopied => 'Enlace del formulario copiado';

  @override
  String get formOpenInBrowser => 'Abrir en el navegador';

  @override
  String get formRotate => 'Restablecer enlace';

  @override
  String get formRotateTitle => '¿Restablecer el enlace del formulario?';

  @override
  String get formRotateBody =>
      'El enlace y el código QR actuales dejarán de funcionar. Comparte el nuevo enlace con quienes deban responder.';

  @override
  String get formPreviewChoose => 'Elegir…';

  @override
  String get formPreviewMap => 'Elegir en un mapa';

  @override
  String get formPreviewFiles => 'Adjuntar archivos';

  @override
  String get formSubmit => 'Enviar';

  @override
  String get orgFeatureMaps => 'Mapas';

  @override
  String get orgFeatureForms => 'Formularios';

  @override
  String get orgMaps => 'Mapas';

  @override
  String get orgMapsHint =>
      'Los mosaicos del mapa se cargan desde este servidor. En producción, aloja los mosaicos en tu propio servidor para que ninguna solicitud salga de tu organización.';

  @override
  String get orgMapsTileUrl => 'Plantilla de URL de mosaicos';

  @override
  String get orgMapsAttribution => 'Atribución';

  @override
  String get orgMapsWmsUrl => 'URL de la capa WMS';

  @override
  String get orgMapsWmsLayers => 'Capas WMS';

  @override
  String get orgMapsWmsLayersHint => 'Nombres de capas separados por comas';

  @override
  String boardDuplicateInBackground(String board) {
    return 'Este $board es grande, así que se copia en segundo plano. Recibirás una notificación cuando la copia esté lista.';
  }

  @override
  String boardDuplicateProgress(String items, int done, int total) {
    return 'Copiando $items… $done de $total';
  }

  @override
  String boardDuplicateFailed(String board, String reason) {
    return 'No se pudo copiar el $board: $reason';
  }

  @override
  String get boardDuplicateKeepWorking => 'Seguir trabajando';

  @override
  String notificationsBoardCopied(String board) {
    return 'Tu copia «$board» está lista';
  }

  @override
  String notificationsBoardCopyFailed(String board) {
    return 'No se pudo copiar «$board»';
  }

  @override
  String autoTrigEveryEcMonth(String day, String time) {
    return 'Cada mes etíope el día $day a las $time';
  }

  @override
  String autoTrigLastDayOfMonth(String time) {
    return 'El último día de cada mes a las $time';
  }

  @override
  String autoTrigLastDayOfEcMonth(String time) {
    return 'El último día de cada mes etíope a las $time';
  }

  @override
  String autoTrigQuarterDay(String day, String period, String time) {
    return 'El día $day de cada $period a las $time';
  }

  @override
  String autoTrigQuarterLastDay(String period, String time) {
    return 'El último día de cada $period a las $time';
  }

  @override
  String get autoPeriodQuarter => 'trimestre';

  @override
  String get autoPeriodEcQuarter => 'trimestre etíope';

  @override
  String get autoPeriodEfyQuarter => 'trimestre del año fiscal etíope (EFY)';

  @override
  String get boardViewTypeTimeline => 'Cronograma';

  @override
  String get boardViewTypeWorkload => 'Carga de trabajo';

  @override
  String scheduleNoDateBody(String items) {
    return 'Esta vista coloca los $items según sus fechas.\nAñade una columna de fecha o cronograma en la vista de tabla para usarla.';
  }

  @override
  String schedulePartial(String loaded, String total, String items) {
    return 'Mostrando $loaded de $total $items';
  }

  @override
  String get scheduleLoadAll => 'Cargar todo';

  @override
  String get timelineZoomDay => 'Días';

  @override
  String get timelineZoomWeek => 'Semanas';

  @override
  String get timelineZoomMonth => 'Meses';

  @override
  String get timelineNoDates => 'Sin fechas';

  @override
  String get workloadNoPeopleTitle => 'Sin columna de personas';

  @override
  String workloadNoPeopleBody(String items) {
    return 'La carga de trabajo cuenta los $items por persona.\nAñade una columna de personas en la vista de tabla para usarla.';
  }

  @override
  String get workloadPeopleFrom => 'Personas de';

  @override
  String get workloadEffortFrom => 'Esfuerzo de';

  @override
  String workloadCountItems(String items) {
    return 'Contar $items';
  }

  @override
  String workloadCapacity(String value) {
    return 'Capacidad: $value por semana';
  }

  @override
  String get workloadCapacityTitle => 'Capacidad semanal por persona';

  @override
  String workloadLeftOut(int unscheduled, int unassigned) {
    return 'Sin contar: $unscheduled sin fechas, $unassigned sin asignar';
  }

  @override
  String get workloadNobody => 'Aún no hay nadie que mostrar';

  @override
  String get workloadFormerMember => 'Antiguo miembro';

  @override
  String get workloadOver => 'Por encima de la capacidad';

  @override
  String get workloadEarlier => 'Semanas anteriores';

  @override
  String get workloadLater => 'Semanas posteriores';

  @override
  String workloadWeekOf(String date) {
    return 'Semana del $date';
  }

  @override
  String get navDashboards => 'Paneles';

  @override
  String get dashNew => 'Nuevo panel';

  @override
  String get dashEmptyTitle => 'Aún no hay paneles';

  @override
  String dashEmptyBody(String boards) {
    return 'Un panel reúne cifras de varios $boards.';
  }

  @override
  String get dashShared => 'Compartido con todos';

  @override
  String get dashShare => 'Compartir con todos';

  @override
  String get dashRefresh => 'Actualizar';

  @override
  String get dashAddWidget => 'Añadir widget';

  @override
  String get dashEditWidget => 'Editar widget';

  @override
  String dashDeleteTitle(String name) {
    return '¿Eliminar «$name»?';
  }

  @override
  String dashDeleteBody(String boards) {
    return 'Los $boards de los que lee no se ven afectados.';
  }

  @override
  String get dashNoWidgetsTitle => 'Aún no hay nada aquí';

  @override
  String dashNoWidgetsBody(String boards) {
    return 'Añade un widget y elige los $boards de los que lee.';
  }

  @override
  String dashUnavailableBoards(int count, String boards) {
    return '$count de los $boards elegidos no están disponibles para ti';
  }

  @override
  String get dashUnassigned => 'Sin asignar';

  @override
  String get dashOther => 'Otros';

  @override
  String get dashNothing => 'Nada que mostrar';

  @override
  String dashMetricCount(String itemsCap) {
    return '$itemsCap';
  }

  @override
  String get dashMetricSum => 'Suma';

  @override
  String get dashMetricAverage => 'Promedio';

  @override
  String get dashByPerson => 'Persona';

  @override
  String get dashTypeNumber => 'Número';

  @override
  String get dashTypeChart => 'Gráfico';

  @override
  String get dashTypeBattery => 'Batería de estado';

  @override
  String get dashShow => 'Mostrar';

  @override
  String get dashGroupBy => 'Dividir por';

  @override
  String get dashChartBar => 'Barras';

  @override
  String get dashChartPie => 'Anillo';

  @override
  String get dashWidgetTitle => 'Título';

  @override
  String get dashWidgetTitleHint => 'Se nombra solo si está vacío';

  @override
  String get dashFullWidth => 'Ancho completo';

  @override
  String get dashNumberColumns => 'Columnas numéricas que usar';

  @override
  String get dashMoveEarlier => 'Mover antes';

  @override
  String get dashMoveLater => 'Mover después';

  @override
  String get authHelpTitle => '¿Problemas para entrar?';

  @override
  String get authHelpBody =>
      'Escribe tu correo y te enviamos un código de 6 dígitos. Es válido durante 10 minutos.\n\n¿No llega? Revisa la carpeta de spam y que la dirección esté bien escrita, y pide otro.\n\n¿Te invitó tu equipo? Usa la dirección a la que llegó la invitación.';

  @override
  String get legalTerms => 'Términos de uso';

  @override
  String get legalPrivacy => 'Política de privacidad';

  @override
  String get legalDraftNotice =>
      'Borrador: este texto aún no ha tenido revisión legal.';

  @override
  String get statusHistoryTitle => 'Historial de estados';

  @override
  String get statusHistoryEmpty => 'Aún no hay cambios de estado registrados';

  @override
  String get statusHistoryRemovedLabel => 'Etiqueta eliminada';

  @override
  String get statusHistoryAutomatic => 'Automático';

  @override
  String statusHistoryDays(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count días',
      one: '1 día',
    );
    return '$_temp0';
  }

  @override
  String statusHistoryHours(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count horas',
      one: '1 hora',
    );
    return '$_temp0';
  }

  @override
  String statusHistoryMinutes(int count) {
    return '$count min';
  }

  @override
  String get agileBackfill => 'Importar historial de estados anterior';

  @override
  String get agileBackfillHint =>
      'Completa los informes con cambios anteriores al registro del historial. Se puede repetir sin riesgo.';

  @override
  String agileBackfillDone(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count cambios añadidos',
      one: '1 cambio añadido',
      zero: 'Nada que añadir',
    );
    return '$_temp0';
  }

  @override
  String get mapGeoJsonExport => 'Exportar GeoJSON';

  @override
  String get mapGeoJsonImport => 'Importar GeoJSON';

  @override
  String get mapGeoJsonInvalid =>
      'Este archivo no es una FeatureCollection de GeoJSON';

  @override
  String get mapGeoJsonProblems => 'Algunos elementos tuvieron problemas:';

  @override
  String mapGeoJsonImported(int count, String item, String items) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Se crearon $count $items',
      one: 'Se creó 1 $item',
    );
    return '$_temp0';
  }

  @override
  String get navDocuments => 'Documentos';

  @override
  String get docNew => 'Nuevo documento';

  @override
  String get docEmptyTitle => 'Aún no hay documentos';

  @override
  String get docEmptyBody =>
      'Escribe notas, planes y actas, y compártelos con tu equipo.';

  @override
  String get docHint =>
      'Empieza a escribir. Usa # para un título y - para una lista.';

  @override
  String get docParagraph => 'Texto';

  @override
  String docHeading(int level) {
    return 'Título $level';
  }

  @override
  String get docBullet => 'Lista con viñetas';

  @override
  String get docNumbered => 'Lista numerada';

  @override
  String get docCheck => 'Lista de tareas';

  @override
  String get docQuote => 'Cita';

  @override
  String get docCode => 'Código';

  @override
  String get docDivider => 'Separador';

  @override
  String get docBlockType => 'Tipo de bloque';

  @override
  String get docBold => 'Negrita';

  @override
  String get docItalic => 'Cursiva';

  @override
  String get docStrike => 'Tachado';

  @override
  String docAddBoard(String board) {
    return 'Enlazar $board';
  }

  @override
  String get docMoveUp => 'Subir';

  @override
  String get docMoveDown => 'Bajar';

  @override
  String get docDeleteBlock => 'Eliminar bloque';

  @override
  String docBoardUnavailable(String board) {
    return '$board: no tienes acceso';
  }

  @override
  String get docShare => 'Quién puede abrirlo';

  @override
  String get docAccessPrivate => 'Solo yo';

  @override
  String get docAccessView => 'Todos pueden leer';

  @override
  String get docAccessEdit => 'Todos pueden editar';

  @override
  String get docReadOnly => 'Solo lectura';

  @override
  String get docSaving => 'Guardando…';

  @override
  String get docNotSaved => 'Sin guardar';

  @override
  String docConflict(String name) {
    return '$name cambió este documento mientras escribías.';
  }

  @override
  String get docUseTheirs => 'Usar la suya';

  @override
  String get docKeepMine => 'Conservar la mía';

  @override
  String get docErrChanged =>
      'Otra persona cambió este documento. Vuelve a cargarlo e inténtalo de nuevo.';

  @override
  String get docHistory => 'Historial';

  @override
  String get docHistoryEmpty => 'Aún no hay versiones anteriores.';

  @override
  String get docExport => 'Exportar como Markdown';

  @override
  String docDeleteTitle(String title) {
    return '¿Eliminar «$title»?';
  }

  @override
  String get docDeleteBody =>
      'El documento y su historial se eliminan para todos.';

  @override
  String get docLeaveTitle => '¿Salir sin guardar?';

  @override
  String get docLeaveBody => 'Tus últimos cambios no están guardados.';

  @override
  String get docLeave => 'Salir';

  @override
  String get billTitle => 'Plan y facturación';

  @override
  String get billBlurb => 'Tu plan, plazas y facturas.';

  @override
  String get billDemoNotice =>
      'Facturación de demostración: no se cobra dinero ni se pide tarjeta.';

  @override
  String get billPlanFree => 'Gratis';

  @override
  String get billPlanPro => 'Pro';

  @override
  String get billPlanTrial => 'Prueba de Pro';

  @override
  String get billCurrentPlan => 'Plan actual';

  @override
  String billEnds(String date) {
    return 'Termina el $date. No se renueva automáticamente.';
  }

  @override
  String get billSeats => 'Plazas';

  @override
  String get billSeatsNote => 'Los lectores e invitados no ocupan plaza.';

  @override
  String billOfLimit(String used, String limit) {
    return '$used de $limit';
  }

  @override
  String billUnlimited(String used) {
    return '$used, sin límite';
  }

  @override
  String billStartTrial(int days) {
    return 'Probar Pro gratis $days días';
  }

  @override
  String get billUpgrade => 'Pasar a Pro';

  @override
  String get billRenew => 'Renovar';

  @override
  String get billAddSeats => 'Añadir plazas';

  @override
  String get billMonthly => 'Mensual';

  @override
  String get billYearly => 'Anual';

  @override
  String billPerSeat(String price) {
    return '$price por plaza';
  }

  @override
  String get billNewTotal => 'Nuevo número de plazas';

  @override
  String billSeatsRange(int min, int max) {
    return 'Escribe un número entre $min y $max';
  }

  @override
  String billTotal(String amount) {
    return 'Total: $amount';
  }

  @override
  String get billProrated =>
      'Solo pagas lo que queda de este período. Verás el importe antes de pagar.';

  @override
  String get billContinue => 'Continuar';

  @override
  String billPayTitle(String amount) {
    return '¿Pagar $amount?';
  }

  @override
  String get billPayDemo => 'Pagar (demostración)';

  @override
  String get billPaidToast => 'Tu plan se ha actualizado.';

  @override
  String get billInvoices => 'Facturas';

  @override
  String get billNoInvoices => 'Aún no hay facturas.';

  @override
  String get billPaid => 'Pagada';

  @override
  String get billPending => 'Sin pagar';

  @override
  String billInvoiceSeats(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count plazas',
      one: '1 plaza',
    );
    return '$_temp0';
  }

  @override
  String billErrSeats(int limit) {
    return 'Tu plan incluye $limit plazas y todas están ocupadas. Un administrador puede añadir plazas en Plan y facturación.';
  }

  @override
  String billErrBoards(int limit, String boards) {
    return 'El plan Gratis incluye $limit $boards. Un administrador puede mejorar el plan en Plan y facturación.';
  }

  @override
  String get billErrTrialUsed => 'La prueba gratuita ya se ha usado.';

  @override
  String get billErrSeatsFixed =>
      'Al renovar se mantienen tus plazas. Añade plazas por separado.';

  @override
  String get billErrSeatsTooFew =>
      'Son menos plazas que las personas que ocupan una.';

  @override
  String get billErrInvoiceExpired =>
      'Esta factura ya no es válida. Empieza de nuevo.';
}
