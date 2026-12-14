from collections import Counter

from sqlalchemy import (
    CheckConstraint,
    ForeignKeyConstraint,
    UniqueConstraint,
)
from sqlalchemy.dialects import postgresql
from sqlalchemy.dialects.postgresql import ExcludeConstraint
from sqlalchemy.orm import configure_mappers
from sqlalchemy.schema import CreateIndex, CreateTable

from app.database.base import Base
import app.database.models


def main():
    configure_mappers()

    metadata = Base.metadata
    dialect = postgresql.dialect()

    errores = []
    totales = Counter()

    print("=" * 65)
    print("KRONO - AUDITORIA DE MODELOS")
    print("=" * 65)

    for tabla in metadata.sorted_tables:
        totales["tablas"] += 1
        totales["columnas"] += len(tabla.columns)
        totales["indices"] += len(tabla.indexes)

        print(f"\nTabla: {tabla.name}")
        print(f"  Columnas: {len(tabla.columns)}")
        print(
            "  PK:",
            ", ".join(c.name for c in tabla.primary_key.columns)
        )

        if not tabla.primary_key.columns:
            errores.append(
                f"{tabla.name}: no tiene llave primaria"
            )

        for restriccion in tabla.constraints:
            if isinstance(restriccion, ForeignKeyConstraint):
                totales["llaves_foraneas"] += 1

                columnas_destino = [
                    elemento.column
                    for elemento in restriccion.elements
                ]

                tabla_destino = columnas_destino[0].table

                nombres_destino = {
                    columna.name
                    for columna in columnas_destino
                }

                claves_validas = [
                    set(tabla_destino.primary_key.columns.keys())
                ]

                for candidata in tabla_destino.constraints:
                    if isinstance(candidata, UniqueConstraint):
                        claves_validas.append(
                            set(candidata.columns.keys())
                        )

                if nombres_destino not in claves_validas:
                    errores.append(
                        f"{tabla.name}: FK {restriccion.name} "
                        f"sin PK o UNIQUE de destino compatible"
                    )

            elif isinstance(restriccion, UniqueConstraint):
                totales["restricciones_unique"] += 1

            elif isinstance(restriccion, CheckConstraint):
                totales["restricciones_check"] += 1

            elif isinstance(restriccion, ExcludeConstraint):
                totales["restricciones_exclusion"] += 1

        try:
            CreateTable(tabla).compile(dialect=dialect)

            for indice in tabla.indexes:
                CreateIndex(indice).compile(dialect=dialect)

        except Exception as error:
            errores.append(
                f"{tabla.name}: error de compilacion: {error}"
            )

    modelos = len(list(Base.registry.mappers))

    if modelos != 52:
        errores.append(
            f"Se esperaban 52 modelos y existen {modelos}"
        )

    if totales["tablas"] != 52:
        errores.append(
            f"Se esperaban 52 tablas y existen {totales['tablas']}"
        )

    if totales["indices"] != 14:
        errores.append(
            "La cantidad de indices explicitos no coincide"
        )

    if totales["restricciones_exclusion"] != 2:
        errores.append(
            "La cantidad de restricciones de exclusion no coincide"
        )

    print("\n" + "=" * 65)
    print("RESUMEN DE AUDITORIA")
    print("=" * 65)

    print(f"Modelos ORM: {modelos}")
    print(f"Tablas: {totales['tablas']}")
    print(f"Columnas: {totales['columnas']}")
    print(f"Llaves foraneas: {totales['llaves_foraneas']}")
    print(f"Restricciones UNIQUE: {totales['restricciones_unique']}")
    print(f"Restricciones CHECK: {totales['restricciones_check']}")
    print(f"Restricciones EXCLUDE: {totales['restricciones_exclusion']}")
    print(f"Indices explicitos: {totales['indices']}")
    print(f"Errores detectados: {len(errores)}")

    if errores:
        print("\nERRORES:")

        for error in errores:
            print(f" - {error}")

        raise SystemExit(1)

    print("\nAUDITORIA ESTRUCTURAL: OK")


if __name__ == "__main__":
    main()