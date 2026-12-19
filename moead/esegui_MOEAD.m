function ris = esegui_MOEAD(aeroporto, seme, opz)
% ESEGUI_MOEAD  Esecuzione completa di MOEA/D su uno scalo (versione funzione del main).
%
%   ris = esegui_MOEAD(aeroporto)
%   ris = esegui_MOEAD(aeroporto, seme)
%   ris = esegui_MOEAD(aeroporto, seme, opz)
%
%   aeroporto  'Trapani' | 'Catania' | 'Roma'
%   seme       seme del generatore casuale (predefinito 1)
%   opz        (facoltativo) struct con:
%                fileUscita  file Excel dei risultati (predefinito
%                            risultati/Risultati_MOEAD_<Scalo>.xlsx)
%                grafici     vero = disegna e salva le figure (predefinito vero)
%
%   ris        risultato di moead.m, con in piu' ris.tempo e ris.info
%
%   Decomposizione con la scalarizzazione di Chebychev aumentata. Figure:
%   MOEAD_fig_archivio_<Scalo>.png e MOEAD_fig_frontiera_<Scalo>.png.

    if nargin < 2 || isempty(seme), seme = 1; end
    if nargin < 3 || isempty(opz),  opz = struct(); end
    radice = fileparts(fileparts(mfilename('fullpath')));      % cartella principale
    addpath(fullfile(radice, 'comune'));
    cartDati = fullfile(radice, 'dati');
    cartRis  = fullfile(radice, 'risultati');
    if ~exist(cartRis, 'dir'), mkdir(cartRis); end

    %% 1) Parametri dell'algoritmo -----------------------------------------
    par = struct();
    par.seme         = seme;    % seme del generatore casuale
    par.pc           = 0.90;    % probabilita' di ricombinazione
    par.pm           = [];      % probabilita' di mutazione per volo ([] = 2/m)
    par.delta        = 0.9;     % probabilita' di scegliere i genitori nel vicinato
                                % (altrimenti in tutta la popolazione)
    par.rho          = 0.01;    % coefficiente del termine aumentato
    par.passiLocali  = 2;       % passi di miglioramento locale per candidato
    par.sostituzione = 'vicinato';  % 'vicinato' (fino a nr soluzioni di P) oppure 'tesi' (solo x^(a))
    par.nr           = 2;       % sostituzioni massime con 'vicinato'
    % par.maxArchivio  = 2000;  % (facoltativo) dimensione massima dell'archivio
    %                           % esterno; commentato = nessun limite
    par.stampaOgni   = 10;      % stampa a video ogni tot generazioni

    % Griglia dei pesi a due strati (Deb e Jain, 2014): H divisioni nello
    % strato esterno, H2 nello strato interno (genera_pesi.m); da qui il
    % numero N di sottoproblemi. Budget di NSGA-II e SMS-EMOA:
    % 100 x (300 + 1) = 30100 valutazioni in tutti gli scali.
    % Qui maxGen = ceil(nValutazioni / N) e le valutazioni di MOEA/D sono
    % N (maxGen + 1), popolazione iniziale compresa: nValutazioni va scelto
    % in modo che N (maxGen + 1) sia il piu' vicino possibile a 30100.
    %   Trapani (N = 147): 204 generazioni -> 147 x 205 = 30135 (+0,1%)
    %   Catania (N = 238): 127 generazioni -> 238 x 128 = 30464 (+1,2%);
    %     valore usato per i 30 semi gia' eseguiti (con 126 generazioni si
    %     avrebbe 238 x 127 = 30226, +0,4%: basterebbe nValutazioni = 29988)
    % Le valutazioni incrementali del miglioramento locale non sono contate.
    % (In alternativa, per piu' generazioni: H = 3, H2 = 2, cioe' N = 77 a
    % Trapani e N = 112 a Catania e a Roma.)
    switch lower(aeroporto)
        case 'trapani',  par.H = 4;  par.H2 = 2;  nValutazioni = 29988;   % 6 obiettivi: N = 126 + 21 = 147, T = 15, 204 generazioni, 30135 valutazioni
        case 'catania',  par.H = 4;  par.H2 = 2;  nValutazioni = 30226;   % 7 obiettivi: N = 210 + 28 = 238, T = 24, 127 generazioni, 30464 valutazioni
        case 'roma',     par.H = 4;  par.H2 = 2;  nValutazioni = 30226;   % 7 obiettivi: N = 210 + 28 = 238, T = 24, 127 generazioni, 30464 valutazioni
        otherwise, error('Scalo non riconosciuto: %s', aeroporto);
    end

    %% 2) Lettura dei dati e costruzione del modello -----------------------
    nomeScalo = [upper(aeroporto(1)) lower(aeroporto(2:end))];
    fileExcel = fullfile(cartDati, [nomeScalo '_ASAP.xlsx']);
    if ~isfield(opz, 'fileUscita'), opz.fileUscita = fullfile(cartRis, ['Risultati_MOEAD_' nomeScalo '.xlsx']); end
    if ~isfield(opz, 'grafici'),    opz.grafici = true; end
    fprintf('Istanza usata: %s\n', fileExcel);
    ist = carica_istanza(fileExcel);
    mdl = costruisci_modello(ist);          % legge anche ideale e anti-ideale
    par.rif = mdl.rif;
    fprintf('Scalo: %s  |  m = %d coppie di voli, n = %d stand | seme %d\n', nomeScalo, mdl.m, mdl.n, par.seme);

    % numero di sottoproblemi (pesi effettivamente generati), dimensione
    % dei vicinati (il 10% di N, arrotondato; almeno 2, perche' servono due
    % genitori distinti) e numero di generazioni che corrisponde alle
    % valutazioni richieste

    nPesi = size(genera_pesi(nnz(par.rif.antiId > par.rif.zid), par.H, par.H2), 1);
    par.T = max(2, round(0.10 * nPesi));
    par.maxGen = ceil(nValutazioni / nPesi);
    
    % par.maxGen = max(ceil(nValutazioni / nPesi),50);
    fprintf('Sottoproblemi N = %d | vicinati T = %d | generazioni %d | valutazioni N (maxGen + 1) = %d\n', ...
            nPesi, par.T, par.maxGen, nPesi * (par.maxGen + 1));

    %% 3) Esecuzione di MOEA/D -----------------------------------------------
    t0 = tic;
    ris = moead(mdl, par);
    ris.tempo = toc(t0);
    fprintf('\nTempo di calcolo: %.1f s\n', ris.tempo);

    %% 4) Controllo indipendente dei vincoli ----------------------------------
    % controlla_vincoli(ist, ris);

    %% 5) Risultati -------------------------------------------------------------
    ris.info = struct('algoritmo', 'MOEA/D', 'scalo', nomeScalo, 'seme', par.seme, ...
                      'N', size(ris.W, 1), 'generazioni', par.maxGen, ...
                      'valutazioni', ris.nValutazioni, 'tempo', round(ris.tempo, 1));
    mostra_risultati(ist, mdl, ris, opz.fileUscita, opz.grafici, par.rif, 'MOEAD_', ris.info);
end
