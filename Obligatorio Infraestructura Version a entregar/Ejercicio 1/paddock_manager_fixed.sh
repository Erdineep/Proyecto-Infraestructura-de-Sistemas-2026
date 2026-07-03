#!/bin/bash

# paddock_manager_fixed.sh - V2.0 (Parcheado)
# Uso: ./paddock_manager_fixed.sh [accion] [parametros...]

ACCION=$1
# FIX: Usamos "$2" entre comillas dobles para capturar el parámetro tal como
# fue ingresado. Esto previene el Word Splitting: sin comillas, Bash divide
# el valor en palabras separadas y cada una se trata como un argumento distinto.
# Nota: para soportar parámetros con espacios desde la línea de comandos,
# el usuario debe pasarlos entre comillas (ej: ./script buscar "Gorra Edicion Especial Monza")
PARAMETRO="$2"

# Usamos la ubicación del propio script como referencia para encontrar el CSV.
# Esto evita que el script falle cuando se ejecuta desde un directorio distinto
# al que contiene los archivos (por ejemplo, al conectarse por SSH el working
# directory inicial puede no ser /home/runner).
SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
ARCHIVO_CSV="$SCRIPT_DIR/inventario_f1.csv"
DIR_MERCADERIA="$SCRIPT_DIR/mercaderia"

if [ -z "$ACCION" ]; then
    echo "Error: Debes especificar una accion (ingresar, buscar, vender, descatalogar)."
    exit 1
fi

case $ACCION in
    buscar)
        # FIX TICKET #104: Se agregan comillas dobles a "$PARAMETRO".
        # Sin ellas, Bash aplica Word Splitting y trata cada palabra como
        # un argumento separado, causando que grep busque en archivos
        # inexistentes en vez de buscar la frase completa en el CSV.
        echo "Buscando '$PARAMETRO' en el inventario..."
        grep "$PARAMETRO" "$ARCHIVO_CSV"
        ;;

    descatalogar)
        # FIX TICKET #105 (parte 1): Validamos que $PARAMETRO no esté vacío
        # ANTES de ejecutar cualquier operación destructiva.
        # Sin esta validación, si el usuario no pasa el nombre de la escudería,
        # Bash expande la variable como cadena vacía y el rm elimina todos los
        # archivos .txt del directorio por Globbing.
        if [ -z "$PARAMETRO" ]; then
            echo "Error: Debes especificar el nombre de la escuderia a descatalogar."
            exit 1
        fi

        echo "Descatalogando productos y manifiestos de la escuderia: $PARAMETRO"

        # FIX TICKET #105 (parte 2): Se usa el nombre exacto del manifiesto
        # ("${PARAMETRO}_manifiesto.txt") en lugar del patrón glob original
        # ("${PARAMETRO}"*.txt). El glob fallaba porque los archivos usan guión
        # bajo como separador (ej: RedBull_manifiesto.txt), y en algunos entornos
        # el patrón no expandía correctamente cuando no había matches, causando
        # que rm intentara borrar el patrón literal y tirara error.
        # Verificamos con -f si el archivo existe antes de borrarlo: si la
        # escudería no tiene manifiesto, lo informamos y continuamos sin abortar.
        MANIFIESTO="$DIR_MERCADERIA/${PARAMETRO}_manifiesto.txt"
        if [ -f "$MANIFIESTO" ]; then
            rm "$MANIFIESTO"
        else
            echo "Aviso: No se encontro manifiesto para '$PARAMETRO' (${MANIFIESTO})."
        fi

        # Comillas dobles en "$PARAMETRO" y "$ARCHIVO_CSV" por consistencia
        # y para evitar problemas si los valores contuvieran espacios.
        sed -i "/$PARAMETRO/d" "$ARCHIVO_CSV"
        echo "Operacion finalizada."
        ;;

    ingresar)
        # FIX: Comillas dobles en "$PARAMETRO" para preservar espacios y
        # caracteres especiales al escribir en el CSV.

        # VALIDACIÓN 1: Contamos los campos separados por coma usando awk.
        # El CSV requiere exactamente 5 campos: ID,Nombre,Escuderia,Stock,Precio.
        # Si el usuario pasa menos (o más), rechazamos la entrada antes de
        # escribir nada, evitando que queden filas malformadas en el archivo.
        CAMPOS=$(echo "$PARAMETRO" | awk -F',' '{ print NF }')
        if [ "$CAMPOS" -ne 5 ]; then
            echo "Error: El producto debe tener exactamente 5 campos (ID,Nombre_del_Producto,Escuderia,Stock,Precio)."
            echo "       Se recibieron $CAMPOS campo(s). Ejemplo: 6,Gorra Mercedes,Mercedes,8,30.00"
            exit 1
        fi

        # VALIDACIÓN 2: Stock (campo 4) debe ser un entero positivo.
        # VALIDACIÓN 3: Precio (campo 5) debe ser un número decimal positivo.
        # Sin estas validaciones se puede ingresar "6,RedBull,RB20,Motor,1"
        # donde "Motor" ocupa el campo Stock, corrompiendo el inventario.
        STOCK=$(echo "$PARAMETRO" | cut -d',' -f4)
        PRECIO=$(echo "$PARAMETRO" | cut -d',' -f5)

        if ! echo "$STOCK" | grep -qE '^[0-9]+$'; then
            echo "Error: El campo Stock debe ser un numero entero positivo (recibido: '$STOCK')."
            exit 1
        fi

        if ! echo "$PRECIO" | grep -qE '^[0-9]+(\.[0-9]+)?$'; then
            echo "Error: El campo Precio debe ser un numero positivo (recibido: '$PRECIO'). Ejemplo: 25.50"
            exit 1
        fi

        # VALIDACIÓN 4: Extraemos el ID (primer campo) y verificamos que no
        # exista ya en el CSV. Sin esta validación, el mismo ID puede ingresarse
        # infinitamente generando duplicados silenciosos.
        NUEVO_ID=$(echo "$PARAMETRO" | cut -d',' -f1)
        if grep -q "^${NUEVO_ID}," "$ARCHIVO_CSV"; then
            echo "Error: Ya existe un producto con el ID '${NUEVO_ID}' en el inventario."
            exit 1
        fi

        echo "Ingresando nuevo producto..."
        # FIX: Verificamos que la escritura al CSV haya tenido éxito antes de
        # informar al usuario. En entornos con filesystem de solo lectura (como
        # el contenedor Docker con read_only:true), el >> falla con error pero
        # Bash continúa ejecutando el resto del script si no chequeamos $?.
        # Sin este chequeo el script imprime "Producto ingresado." aunque no
        # haya escrito nada, y la validación de duplicados nunca funciona
        # porque el CSV nunca cambia.
        if echo "$PARAMETRO" >> "$ARCHIVO_CSV"; then
            echo "Producto ingresado."
        else
            echo "Error: No se pudo escribir en '$ARCHIVO_CSV' (sistema de archivos de solo lectura?)."
            exit 1
        fi
        ;;

    vender)
        echo "Vendiendo 1 unidad del ID: $PARAMETRO"
        echo "Funcion en mantenimiento..."
        ;;

    *)
        echo "Accion no reconocida."
        exit 1
        ;;
esac