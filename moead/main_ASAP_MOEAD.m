%% ========================================================================
%  MAIN_ASAP_MOEAD
%  Risoluzione dell'ASAP multiobiettivo con l'algoritmo MOEA/D
%  (decomposizione con la scalarizzazione di Chebychev aumentata).
%
%  COME SI USA
%    1) i file Excel degli scali e Vettori_ideale_antiideale_ASAP.xlsx devono
%       stare nella cartella dati;
%    2) scegliere lo scalo e il seme qui sotto;
%    3) eseguire lo script.
%  Risultati nella cartella risultati: Risultati_MOEAD_<Scalo>.xlsx (stessi fogli
%  di NSGA-II, piu' il foglio Info) e le figure MOEAD_fig_archivio_<Scalo>.png,
%  MOEAD_fig_frontiera_<Scalo>.png.
%
%  Parametri ed esecuzione sono nella funzione esegui_MOEAD.m; per piu'
%  semi usare esegui_semi.m (cartella principale).
% =========================================================================
clear; clc; close all;
addpath(fullfile(fileparts(mfilename('fullpath')), '..', 'comune'));

aeroporto = 'Catania';              % 'Trapani' | 'Catania' | 'Roma'
seme      = 1;                      % seme del generatore casuale

ris = esegui_MOEAD(aeroporto, seme);
