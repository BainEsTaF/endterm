SELECT t.transfer_id,count(l.entry_id) AS entries,
 count(l.entry_id) FILTER (WHERE l.direction='DEBIT') AS debits,
 count(l.entry_id) FILTER (WHERE l.direction='CREDIT') AS credits,
 COALESCE(sum(CASE WHEN l.direction='DEBIT' THEN l.amount ELSE -l.amount END),0) AS net
FROM transfers t LEFT JOIN ledger_entries l USING(transfer_id)
GROUP BY t.transfer_id
HAVING count(l.entry_id)<>2
 OR count(l.entry_id) FILTER (WHERE l.direction='DEBIT')<>1
 OR count(l.entry_id) FILTER (WHERE l.direction='CREDIT')<>1
 OR COALESCE(sum(CASE WHEN l.direction='DEBIT' THEN l.amount ELSE -l.amount END),0)<>0;
