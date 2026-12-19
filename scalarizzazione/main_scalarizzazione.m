%% ========================================================================
%  MAIN_SCALARIZZAZIONE
%  Approssimazione della frontiera di Pareto dell'ASAP con un metodo di
%  scalarizzazione (Capitolo "Metodi risolutivi" della tesi), a scelta:
%
%    'chebyshev'    scalarizzazione di Chebyshev aumentata: un problema
%                   per ogni vettore di pesi w;
%    'epsvincoli'   metodo degli epsilon-vincoli: un problema per ogni
%                   vettore di soglie eps (e per ogni obiettivo h scelto).
%
%  Tutti i problemi lineari interi sono risolti con CPLEX (cplex.exe,
%  esterno a MATLAB: percorso in opzioni_cplex.m).
%
%  COME SI USA
%    1) i file <Scalo>_ASAP.xlsx e Vettori_ideale_antiideale_ASAP.xlsx devono
%       stare nella cartella dati;
%    2) scegliere lo scalo e il metodo qui sotto;
%    3) eseguire lo script.
%
%  COSA FA
%    1) carica l'istanza e costruisce la formulazione lineare intera della
%       regione ammissibile X (costruisci_milp.m) e la parte comune dei
%       problemi scalarizzati (base_scalare.m);
%    2) genera i parametri del metodo: pesi (genera_pesi.m) oppure soglie
%       (genera_soglie.m);
%    3) per ogni vettore di parametri risolve il problema scalare
%       (costruisci_frontiera.m, risolvi_scalare.m) e raccoglie le soluzioni;
%    4) elimina le soluzioni dominate: quelle rimaste costituiscono
%       l'approssimazione della frontiera di Pareto;
%    5) salva nella cartella risultati i risultati Risultati_<Metodo>_<Scalo>.xlsx
%       (stessi fogli dei codici evolutivi, compreso 'Info', piu' il foglio
%       'Parametri') e .mat, e le figure <Metodo>_fig_archivio_<Scalo>.png e
%       <Metodo>_fig_frontiera_<Scalo>.png (300 dpi, sfondo bianco).
%
%  STRUTTURA DEL CODICE
%    base_scalare.m            obiettivi normalizzati, regione ammissibile e
%                              blocco LP base pre-serializzato
%    scalarizza_chebyshev.m    MILP di Chebyshev aumentato
%    scalarizza_epsvincoli.m   MILP degli epsilon-vincoli
%    genera_pesi.m             griglia regolare di pesi
%    genera_soglie.m           griglia di soglie (ordinate larghe -> strette)
%    costruisci_frontiera.m    ciclo sui vettori di parametri (+ potatura Eps)
%    risolvi_scalare.m         branch-and-bound di CPLEX (+ ricerca a vicinato)
%    lns_scalare.m             ricerca a grande vicinato (sottoproblemi con CPLEX)
%    milp_cplex.m              chiamata a CPLEX (scrittura LP veloce, cplex.exe)
%    opzioni_cplex.m           percorso di cplex.exe, thread, tolleranze, polishing
%    completa_soluzione.m      da un'assegnazione p alle variabili del MILP
%    (gli altri file sono nella cartella comune)
% =========================================================================
clear; clc; close all;
radice = fullfile(fileparts(mfilename('fullpath')), '..');   % cartella principale
addpath(fullfile(radice, 'comune'));
cartDati = fullfile(radice, 'dati');
cartRis  = fullfile(radice, 'risultati');
if ~exist(cartRis, 'dir'), mkdir(cartRis); end

%% 1) Scelta dello scalo e del metodo ---------------------------------------
aeroporto = 'Catania';              % 'Trapani' | 'Catania' | 'Roma'
metodo    = 'chebyshev';           % 'chebyshev' | 'epsvincoli'

%% 2) Parametri ---------------------------------------------------------------
par = struct();
par.seme     = 1;       % seme del generatore casuale (riproducibilita')
par.tempoBB  = 90;      % secondi totali di CPLEX per ogni problema
par.tempoLNS = 0;       % secondi di ricerca a vicinato esterna (0 = disattivata)
par.partenza = 'nessuna';  % 'nessuna': CPLEX parte senza soluzione iniziale
                           % 'archivio': MIP start = migliore soluzione gia' trovata

% --- CPLEX (milp_cplex.m) ---
% thread = 0: CPLEX usa tutti i core. Il percorso di cplex.exe e' in opzioni_cplex.m.
% polishAfter: secondi dopo i quali attivare il Solution Polishing (0 = disattivato).
par.cplex = opzioni_cplex('thread', 0, 'polishAfter', 120);

% --- Chebyshev aumentato ---
par.pesi  = 'griglia';  % 'griglia': tutti i pesi multipli di 1/H (genera_pesi.m)
                        % 'casuali': nPesi vettori estratti a caso sul simplesso,
                        %            piu' i vertici e_r (un solo obiettivo)
par.nPesi = 50;         % numero di pesi casuali (solo con 'casuali')
par.rho   = 0.01;       % coefficiente del termine aumentato
par.tau   = 0.01;       % riferimento z = zid - tau (antiId - zid); 0 = vettore ideale

% --- epsilon-vincoli ---
par.hPrincipale = 1      % obiettivo/i da minimizzare (anche un vettore, es. [1 7])
par.livelli     = [0.20 0.40 0.60 0.80 1]; % livelli delle soglie (obiettivi normalizzati)
% par.rhoEps      = 1e-4;                 % versione aumentata (ottimi forti + chiusura piu' rapida)
par.rhoEps      = 0;                    % 0 = metodo classico della tesi

% Parametri che dipendono dallo scalo:
%   H        divisioni della griglia dei pesi (il numero di pesi cresce in
%            fretta: con 7 obiettivi H = 2 -> 28 pesi, H = 3 -> 84, H = 4 -> 210);
%   nSoglie  numero massimo di vettori di soglie per ogni h.
switch lower(aeroporto)
    case 'trapani',  par.H = 3;  par.nSoglie = 56;
    case 'catania',  par.H = 3;  par.nSoglie = 84;
    case 'roma',     par.H = 3;  par.nSoglie = 84;
    otherwise, error('Scalo non riconosciuto: %s', aeroporto);
end

%% 3) Lettura dei dati e costruzione del modello ---------------------------
nomeScalo = [upper(aeroporto(1)) lower(aeroporto(2:end))];
fileExcel = fullfile(cartDati, [nomeScalo '_ASAP.xlsx']);
fprintf('Istanza usata: %s\n', fileExcel);
ist = carica_istanza(fileExcel);
mdl = costruisci_modello(ist);          % legge anche ideale e anti-ideale
rif = mdl.rif;
P   = costruisci_milp(mdl);             % regione X in forma lineare intera
S   = base_scalare(P, rif);             % obiettivi normalizzati + blocco LP base
noncostanti = S.noncostanti;            % obiettivi non costanti
fprintf('Scalo: %s  |  m = %d coppie di voli, n = %d stand, variabili x: %d\n', ...
        aeroporto, mdl.m, mdl.n, P.N);

%% 4) Parametri del metodo: pesi oppure soglie -----------------------------
rng(par.seme);
switch lower(metodo)
    case 'chebyshev'
        nomeMetodo = 'Chebyshev';
        if strcmpi(par.pesi, 'griglia')
            Wnoncostanti = genera_pesi(nnz(noncostanti), par.H);
        else
            Wnoncostanti = -log(rand(par.nPesi, nnz(noncostanti)));  % uniformi sul simplesso
            Wnoncostanti = [eye(nnz(noncostanti)); Wnoncostanti ./ sum(Wnoncostanti, 2)];
        end
        Par = zeros(size(Wnoncostanti, 1), 7);  Par(:, noncostanti) = Wnoncostanti;  % peso 0 agli obiettivi costanti
        met.costruisci = @(q) scalarizza_chebyshev(S, q, par.rho, par.tau);
        met.nomiPar = {'w1','w2','w3','w4','w5','w6','w7'};
    case 'epsvincoli'
        nomeMetodo = 'EpsVincoli';
        Par = zeros(0, 8);
        for h = par.hPrincipale(:)'
            if ~noncostanti(h), continue; end
            E = genera_soglie(noncostanti, h, par.livelli, par.nSoglie);
            Par = [Par; repmat(h, size(E, 1), 1), E];       %#ok<AGROW>
        end
        met.costruisci = @(q) scalarizza_epsvincoli(S, q(1), q(2:8), par.rhoEps);
        met.nomiPar = {'h','eps1','eps2','eps3','eps4','eps5','eps6','eps7'};
    otherwise
        error('Metodo non riconosciuto: %s', metodo);
end
fprintf('Metodo: %s  |  obiettivi non costanti: %d  |  problemi scalari da risolvere: %d\n\n', ...
        nomeMetodo, nnz(noncostanti), size(Par, 1));

%% 5) Un problema scalare per ogni vettore di parametri ---------------------
tTot = tic;
ris = costruisci_frontiera(ist, mdl, S, rif, Par, met, par);
ris.tempoTotale = toc(tTot);
st = ris.dettaglio.Stato;
nonCert = (st == "B&B + LNS") | (st == "non certificato");
fprintf('\nOttimi certificati: %d | non certificati: %d | inammissibili: %d | senza soluzione: %d\n', ...
        nnz(st == "ottimo"), nnz(nonCert), nnz(st == "inammissibile"), ...
        nnz(st == "nessuna soluzione"));
fprintf('Assegnazioni distinte: %d | soluzioni non dominate: %d | tempo totale: %.0f s\n\n', ...
        ris.nTrovate, size(ris.F, 1), ris.tempoTotale);
if isempty(ris.F), error('Nessuna soluzione trovata: allargare le soglie o aumentare i tempi.'); end

%% 6) Risultati ---------------------------------------------------------------
% Stesso file Excel dei codici evolutivi (fogli 'Frontiera', 'Frontiera
% normalizzata', 'Assegnazioni'): gli indicatori di qualita' leggono allo
% stesso modo le frontiere di tutti i metodi.
base = fullfile(cartRis, ['Risultati_' nomeMetodo '_' nomeScalo]);
info = struct('algoritmo', nomeMetodo, 'scalo', nomeScalo, 'seme', par.seme, ...
              'N', size(Par, 1), 'generazioni', [], 'valutazioni', [], ...
              'tempo', round(ris.tempoTotale, 1));    % N = numero di problemi scalari
mostra_risultati(ist, mdl, ris, [base '.xlsx'], false, rif, [nomeMetodo '_'], info);
T = ris.dettaglio;  T.Stato = cellstr(T.Stato);
num = varfun(@isnumeric, T, 'OutputFormat', 'uniform');   % colonne numeriche
V = T{:, num};  V(isinf(V)) = NaN;  T{:, num} = V;         % Inf (nessuna soglia) -> cella vuota
writetable(T, [base '.xlsx'], 'Sheet', 'Parametri');
ris.par = par;  ris.metodo = nomeMetodo;
save([base '.mat'], '-struct', 'ris');

% grafico 1: soluzioni non dominate al crescere dei problemi risolti
fig1 = figure('Name', ['Andamento di ' nomeMetodo]);
plot(1:size(Par, 1), ris.storia.archivio, 'LineWidth', 1.5); grid on;
xlabel('problemi scalari risolti'); ylabel('soluzioni non dominate');
title(['Soluzioni non dominate (' nomeMetodo ')']);
salva_figura(fig1, fullfile(cartRis, [nomeMetodo '_fig_archivio_' nomeScalo '.png']));

% grafico 2: frontiera in coordinate parallele (come nei codici evolutivi)
[~, hComp] = min(sum(ris.Fn, 2));
fig2 = figure('Name', ['Approssimazione della frontiera di Pareto (' nomeMetodo ')']);
plot(1:7, ris.Fn', 'Color', [0.6 0.6 0.6]); hold on;
plot(1:7, ris.Fn(hComp, :), 'r', 'LineWidth', 2);
set(gca, 'XTick', 1:7, 'XTickLabel', {'f_1','f_2','f_3','f_4','f_5','f_6','f_7'});
ylabel('valore normalizzato (0 = ideale, 1 = anti-ideale)'); grid on;
title(['Soluzioni non dominate, ' nomeMetodo ' (in rosso il compromesso)']);
salva_figura(fig2, fullfile(cartRis, [nomeMetodo '_fig_frontiera_' nomeScalo '.png']));
