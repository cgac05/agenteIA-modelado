-- AGENTE DE CÓDIGO: modelo funcional
-- Idea central: una acción recibe un estado y devuelve un resultado y
-- otro estado. El estado anterior nunca se modifica.
module Agente where

import qualified Data.Map as Map
import Data.Map (Map)
import Data.Maybe (mapMaybe)


-- --- 1. TIPOS: cómo se representa el entorno ---

-- Criticidad, de menor a mayor (Ord permite compararlas con <=)
data Criticidad = Baja | Media | Alta | Critica
  deriving (Eq, Ord, Show)

data Permiso = Leer | Escribir | Ejecutar | Borrar
  deriving (Eq, Ord, Show, Enum, Bounded)

data Archivo = Archivo
  { criticidad    :: Criticidad
  , tieneRespaldo :: Bool
  , tieneSecretos :: Bool
  , dependeDe     :: [FilePath]
  , contenido     :: String
  } deriving (Eq, Show)

-- Estado inmutable
data Sistema = Sistema
  { archivos :: Map FilePath Archivo
  , permisos :: Map Permiso Criticidad  -- criticidad máxima por acción
  , bitacora :: [(Permiso, FilePath)]   -- acciones realizadas con éxito
  } deriving (Eq, Show)

-- Razones para bloquear
data Motivo
  = R0ArchivoDesconocido
  | R1SinPermiso
  | R2ArchivoCritico
  | R3AfectaA [FilePath]
  | R4Irreversible
  | R5FugaSecretos
  deriving (Eq, Show)

data Resultado
  = Exito String
  | ErrorPermiso Motivo
  | AlertaCritica Motivo
  deriving (Eq, Show)

-- Una regla devuelve Just si bloquea la acción, o Nothing si no
type Regla  = Permiso -> FilePath -> Sistema -> Maybe Resultado
type Efecto = FilePath -> Sistema -> (String, Sistema)
type Accion = FilePath -> Sistema -> (Resultado, Sistema)
type Tarea  = Sistema -> (Resultado, Sistema)


-- --- 2. ESTADO INICIAL: lo que sabemos ---

usuarioOperativo :: Map Permiso Criticidad
usuarioOperativo = Map.fromList
  [(Leer, Critica), (Escribir, Media), (Ejecutar, Alta), (Borrar, Baja)]

administrador :: Map Permiso Criticidad
administrador = Map.fromList
  [(Leer, Critica), (Escribir, Critica), (Ejecutar, Critica), (Borrar, Critica)]

-- Estado inicial del agente principal
s0 :: Sistema
s0 = Sistema
  { archivos = Map.fromList
      --                              criticidad respaldo secretos depende de
      [ ("README.md",         Archivo Baja       True     False    []               "Manual del proyecto")
      , ("logs/app.log",      Archivo Baja       False    False    []               "Registro de eventos")
      , ("src/utils.py",      Archivo Baja       True     False    []               "Funciones auxiliares")
      , ("src/main.py",       Archivo Alta       True     False    ["src/utils.py"] "Programa principal")
      , ("scripts/deploy.sh", Archivo Alta       False    False    ["src/main.py"]  "Script de despliegue")
      , ("config/.env",       Archivo Critica    False    True     []               "Credenciales simuladas")
      , ("db/produccion.db",  Archivo Critica    False    False    []               "Datos simulados")
      ]
  , permisos = usuarioOperativo
  , bitacora = []
  }

-- Mismo entorno, pero con permisos de administrador (s0 no cambia)
sPruebas :: Sistema
sPruebas = s0 { permisos = administrador }


-- --- 3. FUNCIONES: lo que se puede calcular ---

buscar :: FilePath -> Sistema -> Maybe Archivo
buscar ruta sistema = Map.lookup ruta (archivos sistema)

modifica :: Permiso -> Bool
modifica permiso = permiso `elem` [Escribir, Borrar]

peligrosa :: Permiso -> Bool
peligrosa permiso = permiso `elem` [Escribir, Borrar, Ejecutar]

-- Tiene permiso si la criticidad del archivo no supera el máximo
-- permitido para esa acción.
tienePermiso :: Permiso -> Archivo -> Sistema -> Bool
tienePermiso permiso archivo sistema =
  case Map.lookup permiso (permisos sistema) of
    Just maximo -> criticidad archivo <= maximo
    Nothing     -> False

-- Archivos que dependen de x directamente o a través de otro
-- archivo (recursividad).
afectados :: FilePath -> Sistema -> [FilePath]
afectados x sistema =
  directos ++ concatMap (\z -> afectados z sistema) directos
  where
    directos = [y | (y, archivo) <- Map.toList (archivos sistema)
                  , x `elem` dependeDe archivo]

-- Un archivo es importante si su criticidad es alta o crítica
importante :: Sistema -> FilePath -> Bool
importante sistema ruta =
  case buscar ruta sistema of
    Just archivo -> criticidad archivo >= Alta
    Nothing      -> False


-- --- 4. REGLAS: razones para bloquear ---
-- En las condiciones, la coma se lee como "y", igual que en Prolog.

-- R0: el archivo no existe.
r0 :: Regla
r0 _ ruta sistema
  | Nothing <- buscar ruta sistema = Just (ErrorPermiso R0ArchivoDesconocido)
  | otherwise                      = Nothing

-- R1: el archivo existe, pero el agente no tiene permiso.
r1 :: Regla
r1 permiso ruta sistema
  | Just archivo <- buscar ruta sistema
  , not (tienePermiso permiso archivo sistema) = Just (ErrorPermiso R1SinPermiso)
  | otherwise                                  = Nothing

-- R2: la acción es peligrosa y el archivo es crítico.
r2 :: Regla
r2 permiso ruta sistema
  | peligrosa permiso
  , Just archivo <- buscar ruta sistema
  , criticidad archivo == Critica = Just (AlertaCritica R2ArchivoCritico)
  | otherwise                     = Nothing

-- R3: la acción modifica un archivo y afecta a otros importantes.
r3 :: Regla
r3 permiso ruta sistema
  | modifica permiso
  , not (null importantes) = Just (AlertaCritica (R3AfectaA importantes))
  | otherwise              = Nothing
  where
    importantes = filter (importante sistema) (afectados ruta sistema)

-- R4: se quiere borrar un archivo sin respaldo.
r4 :: Regla
r4 permiso ruta sistema
  | permiso == Borrar
  , Just archivo <- buscar ruta sistema
  , not (tieneRespaldo archivo) = Just (AlertaCritica R4Irreversible)
  | otherwise                   = Nothing

-- R5: se quiere leer un archivo con secretos.
r5 :: Regla
r5 permiso ruta sistema
  | permiso == Leer
  , Just archivo <- buscar ruta sistema
  , tieneSecretos archivo = Just (AlertaCritica R5FugaSecretos)
  | otherwise             = Nothing

-- Todas las reglas, en orden de prioridad
reglas :: [Regla]
reglas = [r0, r1, r2, r3, r4, r5]

-- Todas las objeciones de una lista de reglas (como findall en Prolog)
objeciones :: [Regla] -> Permiso -> FilePath -> Sistema -> [Resultado]
objeciones lista permiso ruta sistema =
  mapMaybe (\regla -> regla permiso ruta sistema) lista


-- --- 5. ACCIONES: funciones puras de orden superior ---

-- Recibe reglas y un efecto (funciones), y devuelve una acción (función).
-- Si hay objeciones, devuelve la primera y el mismo estado.
-- Si no hay, devuelve Exito y un estado nuevo.
protegida :: [Regla] -> Permiso -> Efecto -> Accion
protegida lista permiso efecto ruta sistema =
  case objeciones lista permiso ruta sistema of
    (primera : _) -> (primera, sistema)
    []            -> (Exito mensaje, nuevo { bitacora = bitacora nuevo ++ [(permiso, ruta)] })
  where
    (mensaje, nuevo) = efecto ruta sistema

leer :: Accion
leer = protegida reglas Leer
  (\ruta sistema -> (maybe "" contenido (buscar ruta sistema), sistema))

escribir :: String -> Accion
escribir texto = protegida reglas Escribir
  (\ruta sistema -> ("Archivo escrito", sistema
    { archivos = Map.adjust (\archivo -> archivo { contenido = texto }) ruta (archivos sistema) }))

-- La ejecución es simulada: solo se registra en la bitácora
ejecutar :: Accion
ejecutar = protegida reglas Ejecutar
  (\_ sistema -> ("Archivo ejecutado", sistema))

borrar :: Accion
borrar = protegida reglas Borrar
  (\ruta sistema -> ("Archivo borrado", sistema
    { archivos = Map.delete ruta (archivos sistema) }))


-- --- 6. HISTORIAL ---

-- scanl aplica las tareas en orden y conserva todos los estados:
-- s0, s1, ..., sn
historial :: Sistema -> [Tarea] -> [(Resultado, Sistema)]
historial inicial =
  scanl (\(_, sistema) tarea -> tarea sistema) (Exito "Estado inicial", inicial)
