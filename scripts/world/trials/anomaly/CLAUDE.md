# Anomalie

`AnomalyTrial` : salle éclairée, `look` s pour l'observer, puis un noir où le décor change (`Anomalies`, suite du catalogue dans `AnomalyDecor` ; mobilier nommé par `RoomBuilder`) ; viser et cliquer de toute distance, `Player.pointer` ; `count` anomalies dont `hard` difficiles, parmi 30 (14 faciles, 16 difficiles) ; un clic à côté retire `miss` s ; perdu : les manquées en rouge, leur descriptif dans la console seulement, `AdminConsole.note` ; décor remis dans le noir de la fin, `RoomTrial.undo_at_end`.
En groupe : anomalies, places et objets tirés au hasard de l'épreuve (`Anomalies.share`, graine commune) : les mêmes chez tous ; pas d'hologrammes.
