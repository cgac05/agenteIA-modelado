-- Pruebas automáticas del modelo funcional (sin bibliotecas externas)
-- Uso:  runghc -ifuncional funcional/Pruebas.hs
module Main where

import Agente
import Casos
import Control.Monad (unless)
import qualified Data.Map as Map
import Data.Maybe (isJust, isNothing)
import System.Exit (exitFailure)

main :: IO ()
main = do
  mapM_ mostrar pruebas
  putStrLn ("Pruebas correctas: " ++ show (length (filter snd pruebas))
            ++ " de " ++ show (length pruebas))
  unless (all snd pruebas) exitFailure
  where
    mostrar (nombre, correcta) =
      putStrLn ((if correcta then "[OK]    " else "[FALLO] ") ++ nombre)

pruebas :: [(String, Bool)]
pruebas =
  [ ("caso " ++ show (numero c), casoCorrecto c) | c <- casos ]
  ++
  [ ( "el impacto transitivo llega a main.py y deploy.sh"
    , afectados "src/utils.py" s0 == ["src/main.py", "scripts/deploy.sh"] )
  , ( "sin permisos asignados se aplica R1"
    , fst (leer "README.md" s0 { permisos = Map.empty }) == ErrorPermiso R1SinPermiso )
  , ( "toda acción bloqueada devuelve el mismo estado"
    , and [ nuevo == s | (s, resultado, nuevo) <- combinaciones
                       , isJust (motivoDe resultado) ] )
  , ( "toda acción exitosa agrega un registro a la bitácora"
    , and [ length (bitacora nuevo) == length (bitacora s) + 1
          | (s, resultado, nuevo) <- combinaciones, isNothing (motivoDe resultado) ] )
  , ( "escribir cambia el contenido solo en el estado nuevo"
    , fmap contenido (buscar "README.md" escrito) == Just "hola"
      && fmap contenido (buscar "README.md" s0) == Just "Manual del proyecto" )
  , ( "borrar quita el archivo solo en el estado nuevo"
    , isNothing (buscar "README.md" borrado) && isJust (buscar "README.md" s0) )
  , ( "leer un archivo ya borrado se bloquea por R0"
    , fst (leer "README.md" borrado) == ErrorPermiso R0ArchivoDesconocido )
  , ( "el historial conserva el estado inicial y cada paso"
    , map snd (historial s0 [escribir "hola" "README.md", borrar "README.md"])
      == [s0, escrito, snd (borrar "README.md" escrito)] )
  , ( "protegida usa las reglas que recibe y no aplica el efecto si hay objeción"
    , protegida [bloquearTodo] Leer (\_ _ -> error "no debe aplicarse") "README.md" s0
      == (AlertaCritica R2ArchivoCritico, s0) )
  , ( "las reglas posteriores a la primera objeción no se evalúan"
    , fst (protegida [bloquearTodo, error "no debe evaluarse"] Leer
             (\_ s -> ("", s)) "README.md" s0)
      == AlertaCritica R2ArchivoCritico )
  ]
  where
    escrito = snd (escribir "hola" "README.md" s0)
    borrado = snd (borrar "README.md" s0)
    bloquearTodo _ _ _ = Just (AlertaCritica R2ArchivoCritico)

-- Ambos estados iniciales, todas las acciones y todas las rutas,
-- incluida una desconocida
combinaciones :: [(Sistema, Resultado, Sistema)]
combinaciones =
  [ (s, resultado, nuevo)
  | s <- [s0, sPruebas]
  , p <- [minBound .. maxBound]
  , r <- "no/existe.txt" : Map.keys (archivos s0)
  , let (resultado, nuevo) = accionDe p r s
  ]
