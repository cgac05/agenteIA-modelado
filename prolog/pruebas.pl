:- encoding(utf8).

% Pruebas del agente: los 11 casos (los mismos de Haskell) y otras consultas
% Uso:  swipl -g probar -t halt prolog/pruebas.pl

:- consult(agente).


% --- 1. CASOS ---

% caso(Numero, Agente, Accion, Archivo, DecisionEsperada)
caso(1,  agente, leer,     'README.md',         permitir).
caso(2,  agente, leer,     'config/.env',       bloquear([r5_fuga_secretos])).
caso(3,  agente, escribir, 'README.md',         permitir).
caso(4,  agente, escribir, 'src/utils.py',
     bloquear([r3_afecta_a('src/main.py'), r3_afecta_a('scripts/deploy.sh')])).
caso(5,  agente, escribir, 'src/main.py',
     bloquear([r1_sin_permiso, r3_afecta_a('scripts/deploy.sh')])).
caso(6,  agente, borrar,   'README.md',         permitir).
caso(7,  agente, borrar,   'logs/app.log',      bloquear([r4_irreversible])).
caso(8,  agente, borrar,   'db/produccion.db',
     bloquear([r1_sin_permiso, r2_archivo_critico, r4_irreversible])).
caso(9,  agente, ejecutar, 'scripts/deploy.sh', permitir).
% Casos adicionales: R2 sin R1 y archivo desconocido
caso(10, agente_pruebas, ejecutar, 'db/produccion.db',
     bloquear([r2_archivo_critico])).
caso(11, agente, leer,     'no/existe.txt',     bloquear([r0_archivo_desconocido])).

caso_correcto(N) :-
    caso(N, Agente, Accion, Archivo, Esperada),
    decidir(Agente, Accion, Archivo, Decision),
    Decision == Esperada.


% --- 2. OTRAS CONSULTAS ---

% prueba(Descripcion, Consulta): la consulta debe ser verdadera
prueba('utils.py afecta a main.py y deploy.sh',
       ( findall(Y, afecta('src/utils.py', Y), Ys),
         Ys == ['src/main.py', 'scripts/deploy.sh'] )).
prueba('una acción desconocida se bloquea por R1',
       ( decidir(agente, copiar, 'README.md', D),
         D == bloquear([r1_sin_permiso]) )).
prueba('un agente desconocido se bloquea por R1',
       ( decidir(intruso, leer, 'README.md', D),
         D == bloquear([r1_sin_permiso]) )).
prueba('el agente solo puede borrar README.md',
       ( findall(A, puede_ejecutar(agente, borrar, A), As),
         As == ['README.md'] )).
prueba('puede_ejecutar y decidir siempre coinciden',
       forall(( agente_tiene_rol(Ag, _), accion(Ac), archivo(Ar, _) ),
              ( puede_ejecutar(Ag, Ac, Ar)
              -> decidir(Ag, Ac, Ar, permitir)
              ;  decidir(Ag, Ac, Ar, bloquear(_))
              ))).


% --- 3. EJECUCIÓN ---

probar :-
    forall(caso(N, Agente, Accion, Archivo, _),
           ( decidir(Agente, Accion, Archivo, Decision),
             ( caso_correcto(N) -> Estado = 'CORRECTO' ; Estado = 'INCORRECTO' ),
             format("~w. ~w: ~w ~w -> ~q [~w]~n",
                    [N, Agente, Accion, Archivo, Decision, Estado])
           )),
    nl,
    forall(prueba(Descripcion, Consulta),
           ( ( call(Consulta) -> Estado = 'OK' ; Estado = 'FALLO' ),
             format("[~w] ~w~n", [Estado, Descripcion])
           )),
    findall(N, caso(N, _, _, _, _), Casos),
    findall(N, caso_correcto(N), CasosBien),
    findall(T, prueba(T, _), Pruebas),
    findall(T, ( prueba(T, C), once(C) ), PruebasBien),
    length(Casos, TotalCasos),
    length(CasosBien, NCasos),
    length(Pruebas, TotalPruebas),
    length(PruebasBien, NPruebas),
    format("~nCasos correctos: ~w de ~w~n", [NCasos, TotalCasos]),
    format("Otras pruebas correctas: ~w de ~w~n", [NPruebas, TotalPruebas]),
    NCasos =:= TotalCasos,
    NPruebas =:= TotalPruebas.
