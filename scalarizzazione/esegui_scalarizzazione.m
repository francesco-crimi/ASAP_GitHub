function [ris, fileUscita] = esegui_scalarizzazione(aeroporto, metodo, seme, par, fileUscita, conGrafici, precaricato)
% ESEGUI_SCALARIZZAZIONE  Un'esecuzione completa di un metodo di scalarizzazione
%                         con un seme (stessi passi di main_scalarizzazione_sequenza.m).
%
%   ris = esegui_scalarizzazione(aeroporto, metodo, seme, par)
%   [ris, fileUscita] = esegui_scalarizzazione(aeroporto, metodo, seme, par, fileUscita, conGrafici, precaricato)
%
%   aeroporto   'Trapani' | 'Catania' | 'Roma'
%   metodo      'chebyshev' | 'epsvincoli'
%   seme        seme del generatore casuale di MATLAB (rng) e di CPLEX
%               (parametro randomseed, uguale per tutte le chiamate di
%               CPLEX dell'esecuzione). Cambia: i pesi casuali
%               (par.pesi = 'casuali'), le soglie estratte quando le
%               combinazioni sono piu' di par.nSoglie, i vicinati della
%               ricerca locale e le scelte interne di CPLEX. Con
%               par.pesi = 'griglia' i pesi NON dipendono dal seme (basta
%               un solo seme: vedi esegui_scalarizzazione_semi.m).
%   par         parametri, gli stessi di main_scalarizzazione_sequenza.m:
%               tempoBB, tempoLNS, partenza ('nessuna' | 'archivio', vedi
%               costruisci_frontiera.m), pesi, nPesi, rho, tau, H,
%               hPrincipale, livelli, nSoglie, rhoEps, cplex (opzioni_cplex.m)
%   fileUscita  (facoltativo) file Excel; predefinito
%               risultati/Risultati_<Metodo>_<Scalo>_seme<k>.xlsx
%   conGrafici  (facoltativo, predefinito false) salva le due figure
%               <Metodo>_fig_archivio_<Scalo>_seme<k>.png e ..._frontiera_...
%   precaricato (facoltativo) struct con campi ist, mdl, S gia' costruiti
%               per lo scalo: evita di rileggere Excel e ricostruire MILP e
%               blocco LP base ad ogni seme nei cicli multi-seme / parfor.
%
%   File scritti (base = fileUscita senza estensione):
%     base.xlsx           fogli dei metodi evolutivi + 'Stato soluzioni' + 'Parametri'
%     base_soluzioni.mat  formato dei metodi evolutivi + ottimoSol e gapRelSol
%     base.mat            struct completa ris (scritto per ultimo: se c'e',
%                         l'esecuzione e' stata completata)
%   La colorazione dei fogli Excel di main_scalarizzazione_sequenza.m
%   (evidenzia_ottimi_excel, che apre Excel) qui non c'e': gli ottimi
%   certificati sono comunque nel foglio 'Stato soluzioni'.

    radice = fileparts(fileparts(mfilename('fullpath')));     % cartella principale
    addpath(fullfile(radice, 'comune'));
    nomeScalo = [upper(aeroporto(1)) lower(aeroporto(2:end))];
    switch lower(metodo)
        case 'chebyshev',  nomeMetodo = 'Chebyshev';
        case 'epsvincoli', nomeMetodo = 'EpsVincoli';
        otherwise, error('Metodo non riconosciuto: %s', metodo);
    end
    if nargin < 5 || isempty(fileUscita)
        fileUscita = fullfile(radice, 'risultati', ...
                              sprintf('Risultati_%s_%s_seme%d.xlsx', nomeMetodo, nomeScalo, seme));
    end
    if nargin < 6 || isempty(conGrafici), conGrafici = false; end
    if nargin < 7, precaricato = []; end
    par.seme = seme;
    if ~isfield(par, 'cplex') || isempty(par.cplex), par.cplex = opzioni_cplex(); end
    if ~isfield(par, 'partenza') || isempty(par.partenza), par.partenza = 'nessuna'; end
    [cart, nomeBase] = fileparts(fileUscita);
    if ~exist(cart, 'dir'), mkdir(cart); end
    base = fullfile(cart, nomeBase);

    %% Dati e modello --------------------------------------------------------
    if ~isempty(precaricato)
        ist = precaricato.ist;
        mdl = precaricato.mdl;
        S   = precaricato.S;
        rif = mdl.rif;
    else
        ist = carica_istanza(fullfile(radice, 'dati', [nomeScalo '_ASAP.xlsx']));
        mdl = costruisci_modello(ist);      % legge anche ideale e anti-ideale
        rif = mdl.rif;
        P   = costruisci_milp(mdl);
        S   = base_scalare(P, rif);         % f7 compatta + blocco LP base
    end
    noncostanti = S.noncostanti;

    %% Parametri del metodo ----------------------------------------------------
    rng(seme);
    % stesso seme anche per CPLEX (ogni chiamata di milp_cplex.m lancia un
    % cplex.exe nuovo e riceve questo comando)
    par.cplex.extra = [par.cplex.extra(:)', {sprintf('set randomseed %d', seme)}];
    switch nomeMetodo
        case 'Chebyshev'
            if strcmpi(par.pesi, 'griglia')
                Wnoncostanti = genera_pesi(nnz(noncostanti), par.H);
            else
                Wnoncostanti = -log(rand(par.nPesi, nnz(noncostanti)));   % uniformi sul simplesso
                Wnoncostanti = [eye(nnz(noncostanti)); Wnoncostanti ./ sum(Wnoncostanti, 2)];
            end
            Par = zeros(size(Wnoncostanti, 1), 7);
            Par(:, noncostanti) = Wnoncostanti;
            met.costruisci = @(q) scalarizza_chebyshev(S, q, par.rho, par.tau);
            met.nomiPar = {'w1','w2','w3','w4','w5','w6','w7'};
        case 'EpsVincoli'
            Par = zeros(0, 8);
            for h = par.hPrincipale(:)'
                if ~noncostanti(h), continue; end          % obiettivo costante: non si minimizza
                E = genera_soglie(noncostanti, h, par.livelli, par.nSoglie);
                Par = [Par; repmat(h, size(E, 1), 1), E];  %#ok<AGROW>
            end
            met.costruisci = @(q) scalarizza_epsvincoli(S, q(1), q(2:8), par.rhoEps);
            met.nomiPar = {'h','eps1','eps2','eps3','eps4','eps5','eps6','eps7'};
    end
    fprintf('%s, %s, seme %d: %d problemi scalari\n', nomeMetodo, nomeScalo, seme, size(Par, 1));

    %% Frontiera ---------------------------------------------------------------
    tTot = tic;
    ris = costruisci_frontiera(ist, mdl, S, rif, Par, met, par);
    ris.tempoTotale = toc(tTot);
    if isempty(ris.F)
        error('%s, %s, seme %d: nessuna soluzione trovata.', nomeMetodo, nomeScalo, seme);
    end
    st = ris.dettaglio.Stato;
    nonCert = (st == "B&B + LNS") | (st == "non certificato");
    fprintf(['%s, %s, seme %d: ottimi %d | non certificati %d | inammissibili %d | ' ...
             'senza soluzione %d | non dominate %d | %.0f s\n'], nomeMetodo, nomeScalo, seme, ...
            nnz(st == "ottimo"), nnz(nonCert), nnz(st == "inammissibile"), ...
            nnz(st == "nessuna soluzione"), size(ris.F, 1), ris.tempoTotale);

    %% Salvataggio ---------------------------------------------------------------
    info = struct('algoritmo', nomeMetodo, 'scalo', nomeScalo, 'seme', seme, ...
                  'N', size(Par, 1), 'generazioni', [], 'valutazioni', [], ...
                  'tempo', round(ris.tempoTotale, 1));    % N = numero di problemi scalari
    mostra_risultati(ist, mdl, ris, fileUscita, false, rif, [nomeMetodo '_'], info);

    ottimoSol = ris.ottimoSol;  gapRelSol = ris.gapRelSol;   %#ok<NASGU>
    save([base '_soluzioni.mat'], 'ottimoSol', 'gapRelSol', '-append');

    Ts = ris.statoSoluzioni;
    Ts.OttimoScalare          = cellstr(Ts.OttimoScalare);
    Ts.ProblemiOttimi         = cellstr(Ts.ProblemiOttimi);
    Ts.ProblemiNonCertificati = cellstr(Ts.ProblemiNonCertificati);
    writetable(Ts, fileUscita, 'Sheet', 'Stato soluzioni');

    T = ris.dettaglio;
    T.Stato              = cellstr(T.Stato);
    T.SoluzioneFrontiera = cellstr(T.SoluzioneFrontiera);
    num = varfun(@isnumeric, T, 'OutputFormat', 'uniform');
    V = T{:, num};  V(isinf(V)) = NaN;  T{:, num} = V;      % Inf (nessuna soglia) -> cella vuota
    writetable(T, fileUscita, 'Sheet', 'Parametri');

    if conGrafici
        suff = sprintf('%s_seme%d', nomeScalo, seme);
        fig1 = figure('Name', ['Andamento di ' nomeMetodo], 'Visible', 'off');
        plot(1:size(Par, 1), ris.storia.archivio, 'LineWidth', 1.5); grid on;
        xlabel('problemi scalari risolti'); ylabel('soluzioni non dominate');
        title(['Soluzioni non dominate (' nomeMetodo ')']);
        salva_figura(fig1, fullfile(cart, [nomeMetodo '_fig_archivio_' suff '.png']));  close(fig1);
        [~, hComp] = min(sum(ris.Fn, 2));
        fig2 = figure('Name', ['Frontiera (' nomeMetodo ')'], 'Visible', 'off');
        plot(1:7, ris.Fn', 'Color', [0.6 0.6 0.6]); hold on;
        plot(1:7, ris.Fn(hComp, :), 'r', 'LineWidth', 2);
        set(gca, 'XTick', 1:7, 'XTickLabel', {'f_1','f_2','f_3','f_4','f_5','f_6','f_7'});
        ylabel('valore normalizzato (0 = ideale, 1 = anti-ideale)'); grid on;
        title(['Soluzioni non dominate, ' nomeMetodo ' (in rosso il compromesso)']);
        salva_figura(fig2, fullfile(cart, [nomeMetodo '_fig_frontiera_' suff '.png']));  close(fig2);
    end

    % struct completa, per ultima: la sua presenza indica un'esecuzione finita
    ris.par = par;  ris.metodo = nomeMetodo;
    save([base '.mat'], '-struct', 'ris');
end
