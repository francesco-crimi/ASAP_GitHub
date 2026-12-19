function oc = opzioni_cplex(varargin)
% OPZIONI_CPLEX  Opzioni con cui milp_cplex.m chiama CPLEX.
%
%   oc = opzioni_cplex()                                 valori predefiniti
%   oc = opzioni_cplex('thread', 4)                      coppie nome/valore
%   oc = opzioni_cplex('thread', 0, 'polishAfter', 120)  attiva il polishing dopo 120 s
%   oc = opzioni_cplex(oc0, 'thread', 4)                 modifica una struct esistente
%
%   Campi:
%     eseguibile   percorso di cplex.exe (Interactive Optimizer)
%     cartella     cartella dei file di lavoro: ogni chiamata di milp_cplex
%                  crea qui una sottocartella con un nome nuovo e la cancella
%                  alla fine, quindi piu' processi (worker in parallelo)
%                  possono usare la stessa cartella senza disturbarsi
%     thread       thread di CPLEX (0 = sceglie CPLEX, cioe' tutti i core).
%                  Con piu' esecuzioni in parallelo conviene dividere i core:
%                  thread = core / numero di esecuzioni contemporanee
%     gapRel       tolleranza relativa sul gap (mipgap): sotto questa soglia
%                  la soluzione e' dichiarata ottima (predefinito 1e-4,
%                  valore standard di CPLEX)
%     gapAbs       tolleranza assoluta sul gap (absmipgap, predefinito 1e-6)
%     polishAfter  secondi di Branch-and-Cut dopo i quali CPLEX commuta in
%                  Solution Polishing (comando 'set mip polishafter time').
%                  0 = disattivato (MATLAB non scrive il comando polishafter)
%     extra        altri comandi per CPLEX, es. {'set mip strategy file 3'}
%     conserva     true: non cancella i file di lavoro (per controllare un
%                  problema a mano); predefinito false

    oc = struct('eseguibile',  'C:\Program Files\IBM\ILOG\CPLEX_Studio222\cplex\bin\x64_win64\cplex.exe', ...
                'cartella',    fullfile(tempdir, 'ASAP_cplex'), ...
                'thread',      0, ...
                'gapRel',      1e-4, ...
                'gapAbs',      1e-6, ...
                'polishAfter', 0, ...
                'extra',       {{}}, ...
                'conserva',    false);
    k = 1;
    if nargin >= 1 && isstruct(varargin{1})
        s = varargin{1};
        for c = fieldnames(s)'
            oc.(c{1}) = s.(c{1});
        end
        k = 2;
    end
    if mod(numel(varargin) - k + 1, 2) ~= 0
        error('opzioni_cplex: le opzioni vanno date a coppie nome, valore.');
    end
    for i = k:2:numel(varargin)
        if ~isfield(oc, varargin{i})
            error('opzioni_cplex: opzione sconosciuta "%s".', varargin{i});
        end
        oc.(varargin{i}) = varargin{i + 1};
    end
    if ~isnumeric(oc.polishAfter) || ~isscalar(oc.polishAfter) || isnan(oc.polishAfter) || oc.polishAfter < 0
        error('opzioni_cplex: polishAfter deve essere uno scalare numerico >= 0 (0 = disattivato).');
    end
    if exist(oc.eseguibile, 'file') ~= 2
        error('CPLEX non trovato in "%s": correggere il percorso in opzioni_cplex.m.', oc.eseguibile);
    end
end
