function ris = esegui_NSGA2(aeroporto, seme, opz)
% ESEGUI_NSGA2  Esecuzione completa di NSGA-II su uno scalo (versione funzione del main).
%
%   ris = esegui_NSGA2(aeroporto)
%   ris = esegui_NSGA2(aeroporto, seme)
%   ris = esegui_NSGA2(aeroporto, seme, opz)
%
%   aeroporto  'Trapani' | 'Catania' | 'Roma'
%   seme       seme del generatore casuale (predefinito 1)
%   opz        (facoltativo) struct con:
%                fileUscita  file Excel dei risultati (predefinito
%                            risultati/Risultati_NSGA2_<Scalo>.xlsx)
%                grafici     vero = disegna e salva le figure (predefinito vero)
%
%   ris        risultato di nsga2.m, con in piu' ris.tempo e ris.info
%
%   Passi: lettura dei dati (cartella dati), costruzione del modello,
%   NSGA-II, controllo indipendente dei vincoli, salvataggio dei risultati
%   (fogli Frontiera, Frontiera normalizzata, Assegnazioni, Info) e delle
%   figure fig_archivio_<Scalo>.png e fig_frontiera_<Scalo>.png.

    if nargin < 2 || isempty(seme), seme = 1; end

    if nargin < 3 || isempty(opz),  opz = struct(); end

    radice = fileparts(fileparts(mfilename('fullpath')));      % cartella principale
    addpath(fullfile(radice, 'comune'));
    cartDati = fullfile(radice, 'dati');
    cartRis  = fullfile(radice, 'risultati');
    if ~exist(cartRis, 'dir'), mkdir(cartRis); end

    %% 1) Parametri dell'algoritmo -----------------------------------------
    par = struct();
    par.seme        = seme;   % seme del generatore casuale (riproducibilita')
    par.pc          = 0.90;   % probabilita' di ricombinazione (crossover)
    par.pm          = [];     % probabilita' di mutazione per gene ([] = 2/m)
    par.noDuplicati = true;   % elimina gli individui ripetuti da P_t U Q_t
    % par.maxArchivio = 1000000;  % (facoltativo) dimensione massima dell'archivio
    %                             % esterno; commentato = nessun limite
    % Obiettivi usati dalla selezione. Ogni cella e' un obiettivo; piu' indici
    % nella stessa cella vengono sommati (Osservazione della tesi sui costi).
    %   {1,2,3,4,5,6,7}        i sette obiettivi del modello
    %   {[1 2 3],4,5,6,7}      costo totale f1+f2+f3 e gli altri quattro
    %   {[1 2 3],[4 5 7],6}    costi (u.m.), tempi (min), preferenze
    par.gruppi      = {1,2,3,4,5,6,7};
    par.stampaOgni  = 10;     % stampa a video ogni tot generazioni

    % Dimensione della popolazione N e numero massimo di generazioni
    switch lower(aeroporto)
        case 'trapani',  par.N = 100;  par.maxGen = 300;
        case 'catania',  par.N = 100;  par.maxGen = 300;
        case 'roma',     par.N = 100;  par.maxGen = 300;
        otherwise, error('Scalo non riconosciuto: %s', aeroporto);
    end

    %% 2) Lettura dei dati e costruzione del modello -----------------------
    nomeScalo = [upper(aeroporto(1)) lower(aeroporto(2:end))];
    fileExcel = fullfile(cartDati, [nomeScalo '_ASAP.xlsx']);
    if ~isfield(opz, 'fileUscita'), opz.fileUscita = fullfile(cartRis, ['Risultati_NSGA2_' nomeScalo '.xlsx']); end
    if ~isfield(opz, 'grafici'),    opz.grafici = true; end
    fprintf('Istanza usata: %s\n', fileExcel);
    ist = carica_istanza(fileExcel);        % dati "grezzi" (voli e stand)

    % costruisce il modello e legge vettore ideale e vettore anti-ideale dello scalo
    % (normalizzazione min-max di ogni obiettivo in [0,1]: 0 = ideale, 1 = anti-ideale)
    mdl = costruisci_modello(ist);
    par.rif = mdl.rif;
    fprintf('Scalo: %s  |  m = %d coppie di voli, n = %d stand, mn = %d variabili | seme %d\n', ...
            nomeScalo, mdl.m, mdl.n, mdl.m*mdl.n, par.seme);
    fprintf('Coppie (v,s) compatibili per dimensione e dogana: %d\n\n', nnz(mdl.compat));

    %% 3) Esecuzione di NSGA-II ---------------------------------------------
    t0 = tic;
    ris = nsga2(mdl, par);
    ris.tempo = toc(t0);
    fprintf('\nTempo di calcolo: %.1f s\n', ris.tempo);

    %% 4) Controllo indipendente dei vincoli
    % controlla_vincoli(ist, ris);

    %% 5) Risultati -----------------------------------------------------------
    ris.info = struct('algoritmo', 'NSGA-II', 'scalo', nomeScalo, 'seme', par.seme, ...
                      'N', par.N, 'generazioni', par.maxGen, ...
                      'valutazioni', par.N * (par.maxGen + 1), 'tempo', round(ris.tempo, 1));
    mostra_risultati(ist, mdl, ris, opz.fileUscita, opz.grafici, par.rif, '', ris.info);
end
