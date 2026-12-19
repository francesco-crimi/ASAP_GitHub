function p = genera_individuo(mdl, w)

% GENERA_INDIVIDUO  Costruisce un'assegnazione iniziale.
%
%   p = genera_individuo(mdl, w)
%
%   Estrarre a caso uno stand per ogni volo produrrebbe quasi sempre
%   soluzioni non ammissibili e di scarsa qualita'. Si usa quindi una
%   costruzione "golosa" randomizzata:
%     1) i voli vengono esaminati in ordine cronologico di inizio sosta
%        (con una perturbazione casuale di +/- 15 minuti, per ottenere
%        individui diversi tra loro);
%     2) per ogni volo si considerano gli stand compatibili che creano il
%        minor numero di conflitti con i voli gia' assegnati (di norma zero);
%     3) tra questi si sceglie lo stand migliore rispetto al vettore di
%        pesi w = (w_1,...,w_7), uno per obiettivo (pesi casuali se w e'
%        vuoto). Al punteggio si aggiunge una piccola penalita' per lo
%        "spreco" dimensionale, cosi' gli stand grandi restano liberi per
%        gli aeromobili che non possono andare altrove (penalita' ridotta
%        per gli individui con un solo peso non nullo). Se piu' stand hanno
%        lo stesso punteggio minimo (a meno di 10^-12), se ne sceglie uno a
%        caso;
%     4) gli eventuali conflitti rimasti vengono eliminati da ripara.m.
%
%   Usando pesi diversi per ogni individuo (compresi i sette vettori
%   unitari, che privilegiano un solo obiettivo) la popolazione iniziale
%   copre gia' zone diverse della frontiera di Pareto.

    m = mdl.m;  n = mdl.n;
    if nargin < 2 || isempty(w)
        w = -log(rand(1, mdl.k));  w = w / sum(w);      % pesi casuali, somma 1
    end
    [~, ordine] = sort(mdl.hatA + 30 * (rand(m, 1) - 0.5));
    % penalita' per lo spreco dimensionale: piu' leggera per gli individui
    % che privilegiano un solo obiettivo (pesi w = e_k), cosi' possono
    % avvicinarsi davvero al minimo di quell'obiettivo
    if nnz(w) == 1
        pesoSpreco = 0.05; 
    else 
        pesoSpreco = 0.3; 
    end

    p = ones(1, m);
    assegnati = false(1, m);
    for v = ordine'
        [K, cand, dF7] = conflitti_candidati(mdl, p, v, assegnati);
        nConf = sum(K, 2);
        buoni = find(nConf == min(nConf));      % candidati con meno conflitti
        st    = cand(buoni);

        % punteggio pesato: obiettivi lineari + incremento di f7 + spreco
        punti = w(7) * dF7(buoni) / mdl.scala(7);
        for k = 1:6
            coef  = mdl.COEF(v + (st - 1) * m + (k - 1) * m * n);
         % indice lineare degli elementi (v, s, k) per tutti gli stand s di cand
            punti = punti + w(k) * coef(:) / mdl.scala(k);
        end
        punti = punti + pesoSpreco * mdl.spreco(v, st)';

        % stand con il punteggio minimo; a parita' se ne sceglie uno a caso
        migliori = find(punti <= min(punti) + 10^-12);
        j = migliori(randi(numel(migliori)));
        p(v) = st(j);
        assegnati(v) = true;
    end
    p = ripara(mdl, p, 20 * m);
end
