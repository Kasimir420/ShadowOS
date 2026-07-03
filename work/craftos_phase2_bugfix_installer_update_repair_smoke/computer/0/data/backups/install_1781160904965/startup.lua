if shell and shell.run then
  shell.run("/boot.lua")
else
  dofile("boot.lua")
end
