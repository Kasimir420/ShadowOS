local width, height = term.getSize()
print("SHADOWOS_PHASE0_CRAFTOS_OK|" .. (_HOST or "HOST_UNBEKANNT") .. "|TERM=" .. width .. "x" .. height)
sleep(0.2)
os.shutdown()
