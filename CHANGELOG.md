# Changelog

Novedades de cada versión de Porket, de la más nueva a la más vieja.

Cada versión es una sección `## X.Y.Z` (la misma versión que `pubspec.yaml`).
El workflow de deploy publica esa sección como notas de la release y no
publica si falta; la app las muestra en **Ajustes → Actualizaciones**.

## 1.1.6

### Compras del mes
- Nueva sección **Compras del mes**, en Inicio y en Ajustes: crea tu lista, elige la cuenta con la que pagas y anota los productos.
- Al comprar, marca el producto y pon lo que costó: se descuenta de esa cuenta y ves cuánto llevas gastado y cuánto te queda.
- Puedes cambiar el nombre o el precio de un producto, o borrarlo. Si ya estaba comprado, su dinero vuelve a la cuenta.
- Toda la lista aparece en el historial como un solo gasto, que se ajusta con cada precio.
- **Repetir lista** la prepara para el mes siguiente, con los productos sin marcar y el precio anterior como referencia.
- Las listas también van en el respaldo.

## 1.1.5

### Todas tus monedas en el widget
- Si tienes movimientos en varias monedas, toca la moneda de la cabecera del widget («CUP ▾») para pasar a USD, EURO o Transferencia, sin abrir la app.
- Cada widget recuerda su moneda: puedes tener uno en CUP y otro en USD.
- Los botones **+ Ingreso** y **− Gasto** del widget abren el formulario con una cuenta de la moneda que estás viendo.

### Arreglos
- Ya se puede cambiar el ícono de la app en **Ajustes → Apariencia**. Antes siempre salía «No se pudo cambiar el ícono».
- Apariencia ahora marca bien el ícono que tienes puesto.

## 1.1.4

### Widget renovado
- Nuevo diseño del widget de la pantalla de inicio: el **balance del mes** se ve en grande y se pone en rojo si es negativo, con tus ingresos y gastos justo debajo.
- Una barra muestra cuánto de lo ingresado ya gastaste, junto a los gastos fijos que te faltan por pagar.
- Indica cuándo se actualizó por última vez («Hoy, 14:32»), así sabes que lo que ves está al día.
- Botones de **+ Ingreso** y **− Gasto** más grandes y con efecto al tocarlos. Si haces el widget más bajo, se ocultan solos los detalles que no caben.
- En modo privado el widget tampoco muestra montos.

### Arreglos
- El widget ahora se actualiza al momento cuando añades, editas o borras un movimiento, y también al salir de la app. Antes, en algunos teléfonos se quedaba con datos viejos.

## 1.1.3

### Ahora somos Porket
- La app cambia de nombre: **Mis Balas** ahora se llama **Porket**. Tus datos, respaldos y ajustes siguen igual, y las actualizaciones llegan como siempre.
- Logo nuevo: un cerdito sonriente. También en el ícono de la app, la pantalla de carga, el widget y la tarjeta para compartir.

### Colores nuevos
- Nueva paleta: rosa sandía en las cabeceras, botones color cacao y fondo blanco cálido.
- Los gastos ahora se ven en salmón; los ingresos siguen en verde para distinguirlos de un vistazo.
- El tema principal en **Ajustes → Apariencia** ahora se llama Porket. Los temas Añil, Morado, Verde y Turquesa y el modo apagón siguen disponibles.
- Íconos de la app con los colores nuevos: Original (blanco), Durazno, Sandía, Melocotón y Cacao. Si ya tenías uno elegido, se mantiene.
- Nuevos colores para cuentas, tarjetas y categorías.

### Detalles
- El widget de la pantalla de inicio estrena colores y su cabecera se lee mejor.
- En Ajustes se muestra la versión real de la app.

## 1.1.2

### ETECSA en Banca móvil
- Banca móvil ahora tiene dos pestañas: **Banca móvil** (BANMET) y **ETECSA**.
- **Mi saldo Cubacel**: la app lee tu saldo, tu paquete de datos y tus bonos sin abrir la ventana del USSD, y guarda la última lectura para verla aunque no tengas cobertura. Se actualiza sola al abrir la pestaña si han pasado más de 30 minutos, o con el botón de actualizar. Solo en Android 8 o más.
- Todos los códigos de Cubacel en un lugar: saldo, datos, bonos, planes de voz y SMS, Plan Amigos, comprar paquetes (*133#), transferir saldo (*234#), recargar con tarjeta, atención al cliente, llamar con «paga el que recibe» o con número privado, buzón de voz e IMEI.
- Cada código trae una explicación corta, así sabes para qué sirve sin buscarlo.

### Detalles
- Las pestañas de Banca móvil y Categorías ahora se leen bien sobre la cabecera de color.
- El código del IMEI (*#06#) abre el marcador, que es donde funciona.

## 1.1.1

### Nueva imagen
- Logo nuevo: la bolsa de dinero. También en el ícono de la app, la pantalla de carga y el widget.
- Colores nuevos: café tostado, negro y verde billete.
- En **Ajustes → Apariencia** eliges el tema de color (cambia las cabeceras y los botones) y el ícono de la app: Original, Crema, Café, Menta o Verde.

### Préstamos y fiados
- Anota quién te debe y a quién le debes, en cualquier moneda, con fecha para devolver.
- Registra abonos o márcalo como saldado; los vencidos se ven en rojo.
- Manda el recordatorio por WhatsApp con un toque, con el nombre y lo que falta por pagar.
- En Inicio verás cuánto te deben y cuánto debes. Van incluidos en el respaldo.

### Modo privado
- Toca el total en Inicio (o el balance en Gráficos) y todos los montos se ocultan con ****, también en el widget. Tócalo otra vez para verlos.

### Modo apagón
- Interfaz negra y mínima que gasta menos batería, para cuando hay que estirar la carga.

### Detalles
- Vibración corta al guardar (se puede apagar en Apariencia).
- Animaciones más suaves entre pantallas y al cambiar los totales.
- Perfil con tu foto; si no pones una, se muestra el logo de la app.

## 1.1.0

### Cuentas de ahorro
- Crea tus cuentas (efectivo, PayPal, banco…) con su moneda y lo que tienes en cada una.
- Cada ingreso o gasto entra o sale de una cuenta, y su saldo se va sumando mes a mes.
- En Inicio verás el total ahorrado, lo que entró, salió y ahorraste este mes, y el saldo de cada cuenta.
- Transfiere entre cuentas sin que cuente como ingreso ni gasto, también entre monedas distintas.
- Tus movimientos anteriores quedan en una cuenta por moneda («Mi dinero CUP»…): renómbrala y ponle su saldo inicial.

### Widget para la pantalla de inicio
- Resumen del mes (ingresos, gastos y balance) y botones para añadir un ingreso o un gasto.

### Mejoras
- Al volver a la app otro día se registran los gastos fijos que tocaban.
- Los montos se pueden pegar con separador de miles (1.234,50).

## 1.0.0

### Primera versión
- Ingresos y gastos con teclado propio, categorías, etiqueta y fecha.
- Monedas CUP, USD, EURO y TRANSFERENCIA: cada movimiento lleva la suya y los totales nunca las mezclan.
- Gráficos: comparación mensual, desglose por categoría y balance acumulado.
- Movimientos que se repiten solos y sección de gastos fijos con su total al mes.
- Banca móvil BANMET: saldo, pagos y transferencias por USSD desde la app.
- Mis tarjetas: número, teléfono y QR siempre a mano, sin internet.
- Copia de seguridad, foto de perfil y tarjeta para compartir la app.
- Actualizaciones desde la propia app, con las novedades de cada versión.
