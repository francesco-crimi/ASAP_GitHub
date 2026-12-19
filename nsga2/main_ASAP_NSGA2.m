%% ========================================================================
%  MAIN_ASAP_NSGA2
%  Risoluzione dell'Airport Stand Allocation Problem (ASAP) multiobiettivo
%  con l'algoritmo evolutivo NSGA-II, per i tre casi studio della tesi:
%  Trapani-Birgi (LICT), Catania-Fontanarossa (LICC), Roma-Fiumicino (LIRF).
%
%  COME SI USA
%    1) i file Trapani_ASAP.xlsx, Catania_ASAP.xlsx, Roma_ASAP.xlsx e
%       Vettori_ideale_antiideale_ASAP.xlsx devono stare nella cartella
%       dati (non serve copiarli qui);
%    2) scegliere lo scalo e il seme qui sotto;
%    3) eseguire lo script.
%  Risultati nella cartella risultati: Risultati_NSGA2_<Scalo>.xlsx (fogli
%  Frontiera, Frontiera normalizzata, Assegnazioni, Info) e le figure
%  fig_archivio_<Scalo>.png, fig_frontiera_<Scalo>.png.
%
%  Tutto il lavoro e' svolto dalla funzione esegui_NSGA2.m, che contiene
%  anche i parametri dell'algoritmo; per piu' semi usare esegui_semi.m
%  (cartella principale).
%
%  STRUTTURA DEL CODICE
%    nsga2/esegui_NSGA2.m          parametri, lettura dei dati, esecuzione, salvataggio
%    nsga2/nsga2.m                 ciclo principale dell'algoritmo
%    comune/carica_istanza.m       lettura dei dati dal file Excel
%    comune/costruisci_modello.m   intervalli I_{v,s}, finestre M_{v,s},
%                                  coefficienti degli obiettivi, matrici
%                                  di adiacenza / sovrapposizione / gruppo
%    comune/genera_individuo.m     costruzione di un'assegnazione iniziale
%    comune/genera_figlio.m        ricombinazione, mutazione e riparazione
%    comune/ripara.m               riparazione delle violazioni dei vincoli
%    comune/conflitti_candidati.m  conflitti di un volo su ogni stand candidato
%    comune/conflitti_e_interferenze.m  conflitti tra tutti i voli e valore di f7
%    comune/valuta.m               vettore obiettivo F(x) e n. di violazioni
%    comune/ordinamento_non_dominato.m  livelli R_1, R_2, ... (non dominanza)
%    comune/distanza_affollamento.m     crowding distance
%    comune/archivio_esterno.m     archivio delle soluzioni non dominate
%    comune/carica_riferimenti.m   lettura di vettore ideale e vettore anti-ideale
%    comune/normalizza.m           normalizzazione min-max degli obiettivi
%    comune/verifica_ammissibilita.m    controllo indipendente dei vincoli
%    comune/mostra_risultati.m     tabelle, grafici ed esportazione su Excel
%    comune/salva_figura.m         salvataggio delle figure (PNG, sfondo bianco)
% =========================================================================
clear; clc; close all;
addpath(fullfile(fileparts(mfilename('fullpath')), '..', 'comune'));

aeroporto = 'Catania';              % 'Trapani' | 'Catania' | 'Roma'
seme      = 1;                      % seme del generatore casuale

ris = esegui_NSGA2(aeroporto, seme);
