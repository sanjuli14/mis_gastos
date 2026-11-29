import 'package:flutter/material.dart';

/// Un código USSD de Transfermóvil / BANMET.
class UssdCode {
  const UssdCode(this.name, this.code, this.icon, {this.param});

  final String name;

  /// Código a marcar. Si lleva `{param}`, se pide ese dato antes de marcar.
  final String code;
  final IconData icon;

  /// Dato que hay que pedir para completar el código (p. ej. número de tarjeta).
  final UssdParam? param;

  String build([String value = '']) => code.replaceAll('{param}', value);

  /// Texto para mostrar, con el parámetro como `<tarjeta>`.
  String get display => param == null ? code : code.replaceAll('{param}', '<${param!.short}>');
}

class UssdParam {
  const UssdParam({required this.label, required this.short, this.minLength = 1, this.maxLength = 19});
  final String label;
  final String short;
  final int minLength;
  final int maxLength;
}

class UssdGroup {
  const UssdGroup(this.title, this.icon, this.codes);
  final String title;
  final IconData icon;
  final List<UssdCode> codes;
}

const ussdAutenticar = UssdCode('Autenticarse', '*444*40*03#', Icons.login_rounded);
const ussdSaldo = UssdCode('Consultar saldo', '*444*46#', Icons.account_balance_wallet_outlined);
const ussdUltimas = UssdCode('Últimas operaciones', '*444*48#', Icons.receipt_long_outlined);
const ussdTransferir = UssdCode('Transferir efectivo', '*444*45#', Icons.swap_horiz_rounded);

/// Códigos manuales de Banco Metropolitano (BANMET) publicados por Transfermóvil.
const ussdGroups = <UssdGroup>[
  UssdGroup('Sesión', Icons.lock_outline_rounded, [
    ussdAutenticar,
    UssdCode('Desconectarse', '*444*70#', Icons.logout_rounded),
  ]),
  UssdGroup('Consultas', Icons.search_rounded, [
    ussdSaldo,
    UssdCode('Consultar servicio', '*444*47#', Icons.receipt_outlined),
    UssdCode('Consulta ONAT', '*444*56#', Icons.account_balance_outlined),
    UssdCode('Consulta ONAT anual', '*444*57#', Icons.calendar_month_outlined),
    ussdUltimas,
    UssdCode('Consulta de límites', '*444*62#', Icons.speed_rounded),
    UssdCode('Consultar todas las cuentas', '*444*58#', Icons.credit_card_rounded),
    UssdCode('Consulta giro postal', '*444*65#', Icons.local_post_office_outlined),
    UssdCode('Localizar transferencia', '*444*73#', Icons.travel_explore_rounded),
    UssdCode('Tipo de cambio', '*444*85#', Icons.currency_exchange_rounded),
  ]),
  UssdGroup('Operaciones', Icons.payments_outlined, [
    ussdTransferir,
    UssdCode('Pagar teléfono', '*444*42#', Icons.phone_outlined),
    UssdCode('Pagar electricidad', '*444*41#', Icons.bolt_outlined),
    UssdCode('Pagar agua', '*444*51#', Icons.water_drop_outlined),
    UssdCode('Pagar gas', '*444*67#', Icons.local_fire_department_outlined),
    UssdCode('Pago ONAT', '*444*43#', Icons.account_balance_outlined),
    UssdCode('Recarga saldo móvil', '*444*54#', Icons.smartphone_rounded),
    UssdCode('Giro postal', '*444*64#', Icons.local_post_office_outlined),
    UssdCode('Nauta (*444*59#)', '*444*59#', Icons.wifi_rounded),
    UssdCode('Nauta (*444*84#)', '*444*84#', Icons.wifi_rounded),
    UssdCode('Nauta (*444*86#)', '*444*86#', Icons.wifi_rounded),
    UssdCode('Recarga de tarjeta propia', '*444*77#', Icons.add_card_rounded),
    UssdCode('Recarga cuentas Joven Club', '*444*93#', Icons.computer_rounded),
  ]),
  UssdGroup('Configuración', Icons.settings_outlined, [
    UssdCode(
      'Registrarse',
      '*444*49*03*{param}#',
      Icons.how_to_reg_outlined,
      param: UssdParam(label: 'Número de tarjeta Telebanca', short: 'tarjeta', minLength: 16, maxLength: 16),
    ),
    UssdCode('Cambio de límites', '*444*61#', Icons.tune_rounded),
    UssdCode('Eliminar registro', '*444*68*03#', Icons.person_remove_outlined),
    UssdCode('Cambio de PIN', '*444*69#', Icons.pin_outlined),
    UssdCode('Asociar cuenta', '*444*60#', Icons.link_rounded),
    UssdCode('Actualizar cuenta', '*444*53#', Icons.sync_rounded),
    UssdCode('Reimpresión de tarjetas', '*444*74#', Icons.print_outlined),
    UssdCode('PIN digital', '*444*79#', Icons.password_rounded),
    UssdCode('Apertura de cuenta MLC', '*444*76#', Icons.account_balance_wallet_outlined),
  ]),
];
