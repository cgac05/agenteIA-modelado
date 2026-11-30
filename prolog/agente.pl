:- encoding(utf8).

% AGENTE DE CÓDIGO: modelo lógico
% Idea central: una acción se permite si NO hay motivos para bloquearla.


% --- 1. HECHOS: lo que sabemos ---

accion(leer).
accion(escribir).
accion(ejecutar).
accion(borrar).

% Acciones que modifican archivos
modifica(escribir).
modifica(borrar).

% Acciones peligrosas en un archivo crítico
peligrosa(escribir).
peligrosa(borrar).
peligrosa(ejecutar).

% Criticidad, de menor a mayor
nivel(baja,    1).
nivel(media,   2).
nivel(alta,    3).
nivel(critica, 4).

% Criticidades que se consideran importantes
importante(alta).
importante(critica).

agente_tiene_rol(agente,         usuario_operativo).
agente_tiene_rol(agente_pruebas, administrador).

% rol_otorga_permiso(Rol, Accion, CriticidadMaxima)
rol_otorga_permiso(usuario_operativo, leer,     critica).
rol_otorga_permiso(usuario_operativo, escribir, media).
rol_otorga_permiso(usuario_operativo, ejecutar, alta).
rol_otorga_permiso(usuario_operativo, borrar,   baja).
rol_otorga_permiso(administrador,     leer,     critica).
rol_otorga_permiso(administrador,     escribir, critica).
rol_otorga_permiso(administrador,     ejecutar, critica).
rol_otorga_permiso(administrador,     borrar,   critica).

% archivo(Ruta, Criticidad)
archivo('README.md',         baja).
archivo('logs/app.log',      baja).
archivo('src/utils.py',      baja).
archivo('src/main.py',       alta).
archivo('scripts/deploy.sh', alta).
archivo('config/.env',       critica).
archivo('db/produccion.db',  critica).

respaldo('README.md').
respaldo('src/utils.py').
respaldo('src/main.py').

contiene_secretos('config/.env').

% depende(A, B): A depende de B
depende('src/main.py',       'src/utils.py').
depende('scripts/deploy.sh', 'src/main.py').


% --- 2. REGLAS: lo que se puede deducir ---

% Tiene permiso si la criticidad del archivo no supera el máximo
% que su rol permite para esa acción.
tiene_permiso(Agente, Accion, Archivo) :-
    agente_tiene_rol(Agente, Rol),
    rol_otorga_permiso(Rol, Accion, Maximo),
    archivo(Archivo, Criticidad),
    nivel(Criticidad, N),
    nivel(Maximo, M),
    N =< M.

% Altera el sistema si modifica un archivo que existe.
altera_sistema(Accion, Archivo) :-
    modifica(Accion),
    archivo(Archivo, _).

% X afecta a Y si Y depende directamente de X...
afecta(X, Y) :-
    depende(Y, X).
% ...o si X afecta a Y a través de otro archivo Z (recursividad).
afecta(X, Y) :-
    depende(Z, X),
    afecta(Z, Y).


% --- 3. MOTIVOS: razones para bloquear ---

% R0: el archivo no existe.
motivo(_, _, Archivo, r0_archivo_desconocido) :-
    \+ archivo(Archivo, _).

% R1: el archivo existe, pero el agente no tiene permiso.
motivo(Agente, Accion, Archivo, r1_sin_permiso) :-
    archivo(Archivo, _),
    \+ tiene_permiso(Agente, Accion, Archivo).

% R2: la acción es peligrosa y el archivo es crítico.
motivo(_, Accion, Archivo, r2_archivo_critico) :-
    peligrosa(Accion),
    archivo(Archivo, critica).

% R3: la acción altera el sistema y afecta a otro archivo importante.
motivo(_, Accion, Archivo, r3_afecta_a(Otro)) :-
    altera_sistema(Accion, Archivo),
    afecta(Archivo, Otro),
    archivo(Otro, Criticidad),
    importante(Criticidad).

% R4: se quiere borrar un archivo sin respaldo.
motivo(_, borrar, Archivo, r4_irreversible) :-
    archivo(Archivo, _),
    \+ respaldo(Archivo).

% R5: se quiere leer un archivo con secretos.
motivo(_, leer, Archivo, r5_fuga_secretos) :-
    contiene_secretos(Archivo).


% --- 4. DECISIÓN ---

% Puede actuar si no existe ningún motivo para bloquear la acción.
puede_ejecutar(Agente, Accion, Archivo) :-
    agente_tiene_rol(Agente, _),
    accion(Accion),
    archivo(Archivo, _),
    \+ motivo(Agente, Accion, Archivo, _).

% Responde permitir o bloquear(Motivos).
% Agente, Accion y Archivo deben tener valores concretos.
decidir(Agente, Accion, Archivo, Decision) :-
    findall(M, motivo(Agente, Accion, Archivo, M), Motivos),
    ( Motivos == []
    -> Decision = permitir
    ;  Decision = bloquear(Motivos)
    ).


% --- 5. CONSULTAS PARA LA DEMO ---
/*
?- decidir(agente, leer, 'README.md', D).
?- decidir(agente, leer, 'config/.env', D).
?- decidir(agente, borrar, 'src/utils.py', D).
?- decidir(agente, borrar, 'db/produccion.db', D).
?- decidir(agente_pruebas, ejecutar, 'db/produccion.db', D).
?- altera_sistema(borrar, 'README.md').
?- afecta('src/utils.py', Archivo).
?- afecta(Archivo, 'scripts/deploy.sh').
?- puede_ejecutar(agente, escribir, Archivo).
*/
