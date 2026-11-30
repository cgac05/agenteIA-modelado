-- Los 11 casos que comparten la simulación y las pruebas.
module Casos where

import Agente
import Data.Maybe (listToMaybe, mapMaybe)

data Caso = Caso
  { numero     :: Int
  , agente     :: String
  , estado     :: Sistema
  , permiso    :: Permiso
  , ruta       :: FilePath
  , esperados  :: [Motivo]   -- vacía = la acción se permite
  }

casos :: [Caso]
casos =
  [ Caso 1  "agente" s0 Leer     "README.md"         []
  , Caso 2  "agente" s0 Leer     "config/.env"       [R5FugaSecretos]
  , Caso 3  "agente" s0 Escribir "README.md"         []
  , Caso 4  "agente" s0 Escribir "src/utils.py"      [R3AfectaA ["src/main.py", "scripts/deploy.sh"]]
  , Caso 5  "agente" s0 Escribir "src/main.py"       [R1SinPermiso, R3AfectaA ["scripts/deploy.sh"]]
  , Caso 6  "agente" s0 Borrar   "README.md"         []
  , Caso 7  "agente" s0 Borrar   "logs/app.log"      [R4Irreversible]
  , Caso 8  "agente" s0 Borrar   "db/produccion.db"  [R1SinPermiso, R2ArchivoCritico, R4Irreversible]
  , Caso 9  "agente" s0 Ejecutar "scripts/deploy.sh" []
  -- Casos adicionales: R2 sin R1 y archivo desconocido
  , Caso 10 "agente_pruebas" sPruebas Ejecutar "db/produccion.db" [R2ArchivoCritico]
  , Caso 11 "agente" s0 Leer     "no/existe.txt"     [R0ArchivoDesconocido]
  ]

-- Elige la acción que corresponde a un permiso
accionDe :: Permiso -> Accion
accionDe Leer     = leer
accionDe Escribir = escribir "Contenido nuevo"
accionDe Ejecutar = ejecutar
accionDe Borrar   = borrar

-- Cada caso se evalúa por separado sobre su estado inicial
resultadoCaso :: Caso -> Resultado
resultadoCaso caso = fst (accionDe (permiso caso) (ruta caso) (estado caso))

motivoDe :: Resultado -> Maybe Motivo
motivoDe (Exito _)              = Nothing
motivoDe (ErrorPermiso motivo)  = Just motivo
motivoDe (AlertaCritica motivo) = Just motivo

-- Todos los motivos para bloquear una solicitud
motivos :: Permiso -> FilePath -> Sistema -> [Motivo]
motivos p r s = mapMaybe motivoDe (objeciones reglas p r s)

-- Comprueba todos los motivos y que la acción devuelva el primero
casoCorrecto :: Caso -> Bool
casoCorrecto caso =
  motivos (permiso caso) (ruta caso) (estado caso) == esperados caso
  && motivoDe (resultadoCaso caso) == listToMaybe (esperados caso)
