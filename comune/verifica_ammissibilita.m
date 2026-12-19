function [ok, msg] = verifica_ammissibilita(ist, p)
% VERIFICA_AMMISSIBILITA  Controllo indipendente dei vincoli del modello.
%
%   [ok, msg] = verifica_ammissibilita(ist, p)
%
%   Ricontrolla una soluzione p (p(v) = indice dello stand assegnato a v)
%   partendo dai dati grezzi "ist" e usando cicli espliciti, senza le
%   matrici precalcolate in costruisci_modello.m. Serve come verifica
%   incrociata del codice vettoriale usato dall'algoritmo.
%
%   Vincoli controllati (numerazione della tesi):
%     2a) compatibilita' dimensionale     w_v <= W_s
%     2b) compatibilita' doganale         |sch_v - SCH_s| <= 1
%     3a) non sovrapposizione sullo stesso stand
%     3b) non sovrapposizione su piazzole sovrapposte (insieme P)
%     4)  rullaggio tra stand adiacenti
%   (il vincolo 1 di assegnamento e' soddisfatto dalla codifica)

    v = ist.voli;  s = ist.stand;
    m = numel(v.w);  T = 1440;
    ok = true;  msg = '';

    % estremi di sosta e intervalli sullo stand assegnato
    tin = zeros(m, 1);  tout = zeros(m, 1);
    for a = 1:m
        st = p(a);
        if v.haArr(a)
            hatA = v.tA(a); 
        else
            hatA = max(0, v.tD(a) - (v.mv(a) + 30)); 
        end
       
        if v.haPar(a), hatD = v.tD(a); 
        else
            hatD = min(T, v.tA(a) + v.mv(a) + 30); 
        end

        tin(a)  = hatA - v.haArr(a) * (v.bA(a) + s.tauIn(st));
        tout(a) = hatD + v.haPar(a) * (v.bD(a) + s.thetaOut(st));

        if v.w(a) > s.W(st)                                         % vincolo 2a
            ok = false; msg = sprintf('%s: apertura alare oltre il limite dello stand %d', v.id{a}, s.id(st)); 
            return;
        end
        if abs(v.sch(a) - s.SCH(st)) > 1                            % vincolo 2b
            ok = false; msg = sprintf('%s: regime doganale incompatibile con lo stand %d', v.id{a}, s.id(st)); 
            return;
        end
    end

    % relazioni tra stand (una coppia puo' essere sia sovrapposta sia adiacente)
    n = numel(s.id);
    relSov = false(n);  relAdj = false(n);
    for a = 1:n
        for b = 1:n
            if a == b, continue; end
            relSov(a, b) = any(s.sovrapposti{a} == s.id(b)) || any(s.sovrapposti{b} == s.id(a));
            relAdj(a, b) = any(s.adiacenti{a} == s.id(b))   || any(s.adiacenti{b} == s.id(a));
        end
    end

    for a = 1:m-1
        for b = a+1:m
            sa = p(a);  sb = p(b);
            stesso      = (sa == sb);
            sovrapposti = relSov(sa, sb);
            adiacenti   = relAdj(sa, sb);
            if ~(stesso || sovrapposti || adiacenti), continue; end

            % vincoli 3a e 3b: I_{a} e I_{b} non devono intersecarsi
            if (stesso || sovrapposti) && tin(a) <= tout(b) && tin(b) <= tout(a)
                ok = false;
                msg = sprintf('%s e %s si sovrappongono sugli stand %d e %d', v.id{a}, v.id{b}, s.id(sa), s.id(sb));
                return;
            end
            % vincolo 4: le finestre di manovra non devono intersecarsi
            if adiacenti && finestre_si_intersecano(v, s, a, sa, b, sb)
                ok = false;
                msg = sprintf('%s e %s manovrano insieme sugli stand adiacenti %d e %d', v.id{a}, v.id{b}, s.id(sa), s.id(sb));
                return;
            end
        end
    end
end

% -------------------------------------------------------------------------
function tf = finestre_si_intersecano(v, s, a, sa, b, sb)
% Vero se M_{a,sa} e M_{b,sb} hanno intersezione non vuota.
    Wa = finestre(v, s, a, sa);  Wb = finestre(v, s, b, sb);
    tf = false;
    for i = 1:size(Wa, 1)
        for j = 1:size(Wb, 1)
            if max(Wa(i, 1), Wb(j, 1)) <= min(Wa(i, 2), Wb(j, 2)), tf = true; return; end
        end
    end
end

function W = finestre(v, s, a, st)
% Finestre di manovra del volo a sullo stand st: una riga [inizio, fine]
% per M^in (se esiste l'arrivo) e una per M^out (se esiste la partenza).
    W = zeros(0, 2);
    if v.haArr(a), W(end+1, :) = [v.tA(a) - v.bA(a) - s.tauIn(st), v.tA(a)]; 
    end
    if v.haPar(a), W(end+1, :) = [v.tD(a), v.tD(a) + v.bD(a) + s.thetaOut(st)]; 
    end
end
