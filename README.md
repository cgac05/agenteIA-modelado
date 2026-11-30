# Modelado lógico y funcional de un agente de IA

Proyecto de la materia **Programación lógica funcional**.

Modela cómo un agente de código decide si puede leer, escribir, ejecutar o
borrar un archivo. La decisión no depende solo de los permisos: también
considera las consecuencias de la acción.

El mismo problema se resuelve con dos paradigmas:

- **Prolog:** una acción se permite si no hay motivos para bloquearla.
- **Haskell:** una acción recibe un estado y devuelve un resultado y otro
  estado. El estado anterior nunca se modifica.

Los archivos del escenario son simulados. El programa no modifica archivos
reales.

## Estructura

```text
prolog/
  agente.pl        Hechos, reglas y decisiones
  pruebas.pl       11 casos y 5 comprobaciones
funcional/
  Agente.hs        Estado inmutable, reglas y acciones
  Casos.hs         Los 11 casos
  Simulacion.hs    Casos, historial de estados e inmutabilidad
  Pruebas.hs       21 pruebas: 11 casos y 10 comprobaciones
```

## Reglas

| Regla | La acción se bloquea si... | Resultado en Haskell |
|---|---|---|
| R0 | El archivo no existe | `ErrorPermiso` |
| R1 | No se tiene permiso | `ErrorPermiso` |
| R2 | Se quiere escribir, borrar o ejecutar un archivo crítico | `AlertaCritica` |
| R3 | Se quiere modificar un archivo que afecta, directa o indirectamente, a otro de criticidad alta o crítica | `AlertaCritica` |
| R4 | Se quiere borrar un archivo sin respaldo | `AlertaCritica` |
| R5 | Se quiere leer un archivo con secretos | `AlertaCritica` |

Prolog muestra todos los motivos. En Haskell, la acción devuelve el primero y
la función `objeciones` permite consultarlos todos.

## Requisitos

- [SWI-Prolog](https://www.swi-prolog.org/) (probado con la versión 11.0.1)
- [GHC](https://www.haskell.org/ghc/) (probado con la versión 9.6.7)

Los siguientes comandos son para PowerShell. Se ejecutan desde la carpeta
principal del repositorio, con `swipl`, `ghc` y `ghci` en el `PATH`.

## Prolog

Ejecutar las pruebas:

```powershell
swipl -g probar -t halt prolog/pruebas.pl
```

Abrir el modelo para hacer consultas:

```powershell
swipl prolog/agente.pl
```

Ejemplos de consultas:

```prolog
decidir(agente, leer, 'config/.env', D).
decidir(agente, borrar, 'src/utils.py', D).
afecta('src/utils.py', Archivo).
puede_ejecutar(agente, escribir, Archivo).
```

Si hay más respuestas, se muestran con `;`. Para salir, se escribe `halt.`.

## Haskell

Compilar y ejecutar las pruebas:

```powershell
New-Item -ItemType Directory -Force build
ghc -Wall -ifuncional -outputdir build/pruebas -o build/pruebas.exe funcional/Pruebas.hs
.\build\pruebas.exe
```

Compilar y ejecutar la simulación:

```powershell
New-Item -ItemType Directory -Force build
ghc -Wall -ifuncional -outputdir build/simulacion -o build/simulacion.exe funcional/Simulacion.hs
.\build\simulacion.exe
```

Abrir GHCi para probar las acciones:

```powershell
ghci -ifuncional funcional/Simulacion.hs
```

Ejemplo que comprueba la inmutabilidad:

```haskell
let (resultado, s1) = borrar "README.md" s0
probar (leer "README.md") s1
probar (leer "README.md") s0
```

El archivo ya no existe en `s1`, pero sigue en `s0`. Para salir, se escribe
`:q`.
