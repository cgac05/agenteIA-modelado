-- Simulación: solo muestra en pantalla lo que calcula el módulo Agente.
--
-- Uso:  runghc -ifuncional funcional/Simulacion.hs
-- Demo: ghci -ifuncional funcional/Simulacion.hs
module Main where

import Agente
import Casos
import qualified Data.Map as Map

main :: IO ()
main = do
  putStrLn "=== 1. CASOS INDEPENDIENTES ==="
  mapM_ mostrarCaso casos
  putStrLn ("Casos correctos: " ++ show (length (filter casoCorrecto casos))
            ++ " de " ++ show (length casos))

  putStrLn "\n=== 2. HISTORIAL DE ESTADOS ==="
  let estados = historial s0 (map snd tareas)
      final   = snd (last estados)
  mapM_ mostrarPaso (zip3 [0 ..] ("Inicio" : map fst tareas) estados)

  putStrLn "\n=== 3. INMUTABILIDAD ==="
  mostrarEstado "Estado inicial (s0)" s0
  mostrarEstado ("Estado final (s" ++ show (length tareas) ++ ")") final

-- Los casos 1 a 9 en secuencia. Al final se intenta leer el archivo
-- borrado: ya no existe en el estado nuevo, pero sigue en s0.
tareas :: [(String, Tarea)]
tareas =
  [ (show (permiso c) ++ " " ++ ruta c, accionDe (permiso c) (ruta c))
  | c <- take 9 casos ]
  ++ [("Leer README.md (ya borrado)", leer "README.md")]

mostrarCaso :: Caso -> IO ()
mostrarCaso caso =
  putStrLn (show (numero caso) ++ ". " ++ agente caso ++ ": "
            ++ show (permiso caso) ++ " " ++ ruta caso
            ++ " -> " ++ show (resultadoCaso caso)
            ++ (if casoCorrecto caso then " [CORRECTO]" else " [INCORRECTO]"))

mostrarPaso :: (Int, String, (Resultado, Sistema)) -> IO ()
mostrarPaso (n, nombre, (resultado, sistema)) =
  putStrLn ("s" ++ show n ++ ": " ++ nombre ++ " -> " ++ show resultado
            ++ " | archivos: " ++ show (Map.size (archivos sistema))
            ++ ", bitácora: " ++ show (length (bitacora sistema)))

mostrarEstado :: String -> Sistema -> IO ()
mostrarEstado nombre sistema = do
  putStrLn (nombre ++ ":")
  putStrLn ("  Archivos: " ++ show (Map.keys (archivos sistema)))
  putStrLn ("  README.md: " ++ maybe "no existe" contenido (buscar "README.md" sistema))
  putStrLn ("  Bitácora: " ++ show (bitacora sistema))

-- Para la demo en GHCi: muestra el resultado y si el estado cambió.
-- Ejemplo: probar (leer "README.md") s0
probar :: Tarea -> Sistema -> IO ()
probar tarea sistema = do
  let (resultado, nuevo) = tarea sistema
  print resultado
  putStrLn ("Estado devuelto: "
            ++ (if nuevo == sistema then "igual" else "diferente") ++ " al anterior")
