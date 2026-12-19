function ris = costruisci_frontiera(ist, mdl, S, rif, Par, metodo, par)
% COSTRUISCI_FRONTIERA  Approssima la frontiera di Pareto risolvendo un
%                       problema scalarizzato per ogni vettore di parametri.
%
%   ris = costruisci_frontiera(ist, mdl, S, rif, Par, metodo, par)
%
%   par   tempoBB, tempoLNS (secondi per ogni problema), cplex (opzioni di
%         CPLEX, opzioni_cplex.m; se manca si usano quelle predefinite) e
%         partenza (punto di partenza dato a CPLEX):
%           'nessuna'  (predefinito) CPLEX parte senza soluzione iniziale:
%                      ogni problema scalare e' risolto da solo, senza
%                      soluzioni esterne;
%           'archivio' MIP start = la soluzione gia' trovata (nei problemi
%                      precedenti) migliore per questo problema e che ne
%                      rispetta i vincoli; se nessuna li rispetta, si parte
%                      senza soluzione iniziale.
%
%   Per il metodo degli epsilon-vincoli applica due potature ESATTE a 0 s:
%     1) inammissibilita': se un problema con soglie epsA e' gia' risultato
%        inammissibile e epsCur <= epsA su tutti gli obiettivi, anche il
%        nuovo problema e' matematicamente inammissibile;
%     2) riuso di ottimi certificati: se per lo stesso obiettivo h esiste
%        un ottimo certificato p* per soglie epsA >= epsCur e p* rispetta
%        ancora le soglie piu' strette epsCur, allora p* e' gia' ottimo
%        certificato anche per epsCur.
%
%   Campi restituiti in ris:
%     F, Fn, X, nTrovate, storia  campi standard compatibili con mostra_risultati.m
%     ottimoSol       (nSol x 1) logico: true se Sol h e' ottimo certificato
%                     di almeno un problema scalare
%     gapRelSol       (nSol x 1) miglior gap relativo % tra i problemi scalari
%                     che hanno generato Sol h (0 se ottimo certificato)
%     statoSoluzioni  tabella per il foglio Excel 'Stato soluzioni'
%     dettaglio       tabella per il foglio Excel 'Parametri' (include
%                     LimiteInferiore, GapRelativo_perc, GapAssoluto e
%                     SoluzioneFrontiera)
%     Pq              (nP x m) assegnazione trovata da OGNI problema scalare
%                     (riga i = problema i, stessa numerazione di 'Parametri'),
%                     comprese quelle dominate; riga di zeri se il problema
%                     non ha una soluzione ammissibile verificata. Serve a
%                     frontiere_scalarizzazioni.m (cartella indicatori) per
%                     costruire le frontiere filtrate sul gap con le loro
%                     assegnazioni. I file prodotti prima di questa versione
%                     non hanno Pq (ne' GapAssoluto): frontiere_scalarizzazioni
%                     li legge comunque.
%     nSaltatiInamm, nSaltatiOtt  contatori di problemi EpsVincoli decisi in 0 s
%
%   GAP ASSOLUTO del problema i (colonna GapAssoluto):
%     0 se il problema e' "ottimo"; altrimenti max(0, valore - limite) se
%     ValoreScalare e LimiteInferiore sono entrambi finiti; NaN negli altri
%     casi (nessun limite dimostrato, nessuna soluzione, soluzione scartata).

    nP = size(Par, 1);  m = mdl.m;
    if isfield(par, 'cplex') && ~isempty(par.cplex), oc = par.cplex; else, oc = opzioni_cplex(); end
    if isfield(par, 'partenza') && ~isempty(par.partenza), partenza = lower(par.partenza); else, partenza = 'nessuna'; end
    if ~any(strcmp(partenza, {'nessuna', 'archivio'}))
        error('par.partenza deve essere ''nessuna'' oppure ''archivio'' (ricevuto ''%s'').', par.partenza);
    end
    X = zeros(0, m);  Ftutte = zeros(0, 7);
    Xottimo = false(0, 1);
    Pq = zeros(nP, m);
    stato  = strings(nP, 1);
    valore = nan(nP, 1);  limite = nan(nP, 1);
    gapRel = nan(nP, 1);  tempo  = nan(nP, 1);
    Fq = nan(nP, 7);
    ris.storia.archivio = zeros(nP, 1);

    % ---- archivi per potatura esatta di EpsVincoli (0 s) ----------------
    isEps = numel(metodo.nomiPar) == 8 && strcmp(metodo.nomiPar{1}, 'h');
    inammEps = zeros(0, 7);
    ottH     = zeros(0, 1);
    ottEps   = zeros(0, 7);
    ottP     = zeros(0, m);
    ottFn    = zeros(0, 7);
    nSaltatiInamm = 0;
    nSaltatiOtt   = 0;

    for i = 1:nP
        M = metodo.costruisci(Par(i, :));
        tagSaltato = "";

        if isEps
            hCur   = Par(i, 1);
            epsCur = Par(i, 2:8);
            epsCur(isnan(epsCur)) = Inf;

            % 1) potatura esatta per inammissibilita'
            if ~isempty(inammEps) && any(all(epsCur <= inammEps, 2))
                p = [];
                esito = struct('stato', "inammissibile", 'valore', NaN, ...
                               'limite', -Inf, 'gapRelPerc', NaN, 'tempo', 0);
                tagSaltato = " [saltato]";
                nSaltatiInamm = nSaltatiInamm + 1;
            end

            % 2) riuso esatto di un ottimo certificato con stesso h
            if tagSaltato == "" && ~isempty(ottH)
                vincCur = isfinite(epsCur);
                cand = find(ottH == hCur & all(epsCur <= ottEps, 2));
                for idxC = cand(:)'
                    if all(ottFn(idxC, vincCur) <= epsCur(vincCur) + 1e-9)
                        p = ottP(idxC, :);
                        vOpt = M.valore(p);
                        esito = struct('stato', "ottimo", 'valore', vOpt, ...
                                       'limite', vOpt, 'gapRelPerc', 0, 'tempo', 0);
                        tagSaltato = " [riuso]";
                        nSaltatiOtt = nSaltatiOtt + 1;
                        break;
                    end
                end
            end
        end

        if tagSaltato == ""
            % ---- punto di partenza (solo con par.partenza = 'archivio') -
            p0 = [];
            if strcmp(partenza, 'archivio')
                vMigliore = Inf;
                for r = 1:size(X, 1)
                    if ~M.ammissibile(X(r, :)), continue; end
                    vc = M.valore(X(r, :));
                    if vc < vMigliore, vMigliore = vc;  p0 = X(r, :); end
                end
            end

            % ---- soluzione con CPLEX ------------------------------------
            [p, esito] = risolvi_scalare(M, S, mdl, p0, par.tempoBB, par.tempoLNS, oc);
        end

        stato(i)  = esito.stato;
        valore(i) = esito.valore;
        limite(i) = esito.limite;
        gapRel(i) = esito.gapRelPerc;
        tempo(i)  = esito.tempo;

        if ~isempty(p)
            % ---- verifica indipendente ----------------------------------
            [F, viol] = valuta(mdl, p);
            [ok, msg] = verifica_ammissibilita(ist, p);
            if viol > 0 || ~ok
                warning('problema %d: soluzione non ammissibile (%s), scartata.', i, msg);
                stato(i)  = "non ammissibile";
                gapRel(i) = NaN;
            else
                Fq(i, :) = F;
                Pq(i, :) = p;
                [trovata, pos] = ismember(p, X, 'rows');
                if ~trovata
                    X(end+1, :)       = p;                         %#ok<AGROW>
                    Ftutte(end+1, :)  = F;                         %#ok<AGROW>
                    Xottimo(end+1, 1) = (stato(i) == "ottimo");    %#ok<AGROW>
                elseif stato(i) == "ottimo"
                    Xottimo(pos) = true;
                end
            end
        end

        % ---- aggiorna gli archivi di potatura (solo dopo verifica) ------
        if isEps && tagSaltato == ""
            if stato(i) == "inammissibile"
                inammEps(end+1, :) = epsCur;                       %#ok<AGROW>
            elseif stato(i) == "ottimo" && ~isempty(p)
                [~, ~, fnOtt] = completa_soluzione(S, p);
                ottH(end+1, 1)   = hCur;                           %#ok<AGROW>
                ottEps(end+1, :) = epsCur;                         %#ok<AGROW>
                ottP(end+1, :)   = p;                              %#ok<AGROW>
                ottFn(end+1, :)  = fnOtt;                          %#ok<AGROW>
            end
        end

        ris.storia.archivio(i) = size(insieme_non_dominato(Ftutte), 1);

        % ---- stampa di avanzamento con bound e gap relativo % -----------
        if stato(i) == "ottimo"
            strGap = tagSaltato;
        elseif isfinite(gapRel(i))
            strGap = sprintf(' (bound %8.5f, gap %5.1f%%)', limite(i), gapRel(i));
        elseif stato(i) == "B&B + LNS" || stato(i) == "non certificato"
            strGap = ' (bound n.d.)';
        else
            strGap = tagSaltato;
        end
        fprintf('  problema %3d/%d: %-17s valore %9.5f%s  %6.1f s   non dominate: %d\n', ...
                i, nP, stato(i), valore(i), strGap, tempo(i), ris.storia.archivio(i));
    end

    if isEps && (nSaltatiInamm + nSaltatiOtt > 0)
        fprintf('  [Potatura EpsVincoli] saltati in 0 s: %d inammissibili + %d ottimi riusati (%d/%d)\n', ...
                nSaltatiInamm, nSaltatiOtt, nSaltatiInamm + nSaltatiOtt, nP);
    end
    ris.nSaltatiInamm = nSaltatiInamm;
    ris.nSaltatiOtt   = nSaltatiOtt;

    % ---- frontiera: solo soluzioni non dominate ----------------------------
    % Le assegnazioni certificate ottime precedono le altre: a parita' di F
    % insieme_non_dominato conserva l'assegnazione certificata ottima.
    [~, ordPref] = sort(~Xottimo);
    X = X(ordPref, :);  Ftutte = Ftutte(ordPref, :);

    [~, tieni] = insieme_non_dominato(Ftutte);
    ris.F = Ftutte(tieni, :);  ris.X = X(tieni, :);
    [ris.F, o] = sortrows(ris.F);  ris.X = ris.X(o, :);
    ris.Fn = normalizza(ris.F, rif.zid, rif.antiId);
    ris.nTrovate = size(X, 1);

    % ---- collegamento problemi scalari <-> soluzioni della frontiera -------
    nSol = size(ris.X, 1);
    solFront = repmat("Dominata", nP, 1);
    solFront(all(Pq == 0, 2)) = "-";
    ottimoSol  = false(nSol, 1);
    gapRelSol  = nan(nSol, 1);
    probOttStr = strings(nSol, 1);
    probNonStr = strings(nSol, 1);

    idxFrontPerProb = zeros(nP, 1);
    for i = 1:nP
        if all(Pq(i, :) == 0), continue; end
        [inF, pos] = ismember(Pq(i, :), ris.X, 'rows');
        if ~inF && nSol > 0
            pos = find(all(abs(ris.F - Fq(i, :)) <= 1e-9, 2), 1);
            inF = ~isempty(pos);
        end
        if inF
            idxFrontPerProb(i) = pos;
            solFront(i) = sprintf("Sol %d", pos);
        end
    end

    for h = 1:nSol
        chi    = find(idxFrontPerProb == h);
        chiOtt = chi(stato(chi) == "ottimo");
        chiNon = chi(stato(chi) ~= "ottimo");
        ottimoSol(h) = ~isempty(chiOtt);
        if ~isempty(chiOtt), probOttStr(h) = strjoin(string(chiOtt), ", "); else, probOttStr(h) = "-"; end
        if ~isempty(chiNon), probNonStr(h) = strjoin(string(chiNon), ", "); else, probNonStr(h) = "-"; end
        if ottimoSol(h)
            gapRelSol(h) = 0;
        else
            gVal = gapRel(chiNon);
            gVal = gVal(isfinite(gVal));
            if ~isempty(gVal), gapRelSol(h) = min(gVal); end
        end
    end

    ris.ottimoSol = ottimoSol;
    ris.gapRelSol = gapRelSol;

    etichettaOtt = repmat("NO", nSol, 1);
    etichettaOtt(ottimoSol) = "SI";
    FsolNat = ris.F;
    if nSol > 0, FsolNat(:, 6) = -FsolNat(:, 6); end

    ris.statoSoluzioni = [table((1:nSol)', etichettaOtt, gapRelSol, probOttStr, probNonStr, ...
                                'VariableNames', {'Soluzione', 'OttimoScalare', ...
                                                  'MinGapRelativo_perc', 'ProblemiOttimi', ...
                                                  'ProblemiNonCertificati'}), ...
                          array2table(FsolNat, 'VariableNames', {'f1','f2','f3','f4','f5','f6','f7'})];

    % ---- gap assoluto di ogni problema (0 per gli ottimi) --------------------
    gapAbs = nan(nP, 1);
    gapAbs(stato == "ottimo") = 0;
    conLimite = stato ~= "ottimo" & stato ~= "non ammissibile" & isfinite(valore) & isfinite(limite);
    gapAbs(conLimite) = max(0, valore(conLimite) - limite(conLimite));

    Fnat = Fq;  Fnat(:, 6) = -Fnat(:, 6);
    ris.dettaglio = [array2table(Par, 'VariableNames', metodo.nomiPar), ...
                     table(stato, valore, limite, gapRel, gapAbs, tempo, solFront, 'VariableNames', ...
                           {'Stato', 'ValoreScalare', 'LimiteInferiore', ...
                            'GapRelativo_perc', 'GapAssoluto', 'Tempo_s', 'SoluzioneFrontiera'}), ...
                     array2table(Fnat, 'VariableNames', {'f1','f2','f3','f4','f5','f6','f7'})];

    % assegnazioni di tutti i problemi scalari (salvate nel .mat con ris)
    ris.Pq = Pq;
end
