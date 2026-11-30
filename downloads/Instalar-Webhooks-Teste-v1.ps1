$ErrorActionPreference='Stop'
$principal=[Security.Principal.WindowsPrincipal]::new([Security.Principal.WindowsIdentity]::GetCurrent())
if(!$principal.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)){throw 'Abra PowerShell como Administrador.'}
[Net.ServicePointManager]::SecurityProtocol=[Net.SecurityProtocolType]::Tls12
$root='C:\GlobalChasePainel-v0.2.0\GlobalChase'
$private='C:\ProgramData\GlobalChasePanel\payments'
$configPath=Join-Path $private 'config.private.json'
$config=[IO.File]::ReadAllText($configPath)|ConvertFrom-Json
if($config.mode -ne 'test' -or $config.enabled){throw 'Este instalador aceita apenas ambiente de teste com checkout desativado.'}
$utf8=New-Object System.Text.UTF8Encoding($false)
$payload=@'
{"includes/payments-webhook.php": "PD9waHAKZGVjbGFyZShzdHJpY3RfdHlwZXM9MSk7CmZ1bmN0aW9uIGdjX3doX2NvbmZpZygpOmFycmF5IHsKICRwPSdDOi9Qcm9ncmFtRGF0YS9HbG9iYWxDaGFzZVBhbmVsL3BheW1lbnRzL2NvbmZpZy5wcml2YXRlLmpzb24nOwogJGM9anNvbl9kZWNvZGUoKHN0cmluZylmaWxlX2dldF9jb250ZW50cygkcCksdHJ1ZSwzMixKU09OX1RIUk9XX09OX0VSUk9SKTsKIGlmKCFpc19hcnJheSgkYyl8fCFpbl9hcnJheSgkY1snbW9kZSddPz9udWxsLFsndGVzdCcsJ2xpdmUnXSx0cnVlKSl0aHJvdyBuZXcgUnVudGltZUV4Y2VwdGlvbignQ29uZmlndXJhdGlvbiB1bmF2YWlsYWJsZS4nKTtyZXR1cm4gJGM7Cn0KZnVuY3Rpb24gZ2Nfd2hfc3RyaXBlX3ZlcmlmeShzdHJpbmcgJHJhdyxzdHJpbmcgJGhlYWRlcixzdHJpbmcgJHNlY3JldCxpbnQgJG5vdyk6dm9pZCB7CiBpZigkc2VjcmV0PT09Jyd8fCFzdHJfc3RhcnRzX3dpdGgoJHNlY3JldCwnd2hzZWNfJykpdGhyb3cgbmV3IFJ1bnRpbWVFeGNlcHRpb24oJ1JlY2VpdmVyIG5vdCBjb25maWd1cmVkLicpOwogJHQ9bnVsbDskc2lnbmF0dXJlcz1bXTsKIGZvcmVhY2goZXhwbG9kZSgnLCcsJGhlYWRlcikgYXMgJHBpZWNlKXskcGFpcj1leHBsb2RlKCc9Jyx0cmltKCRwaWVjZSksMik7aWYoY291bnQoJHBhaXIpIT09Miljb250aW51ZTtpZigkcGFpclswXT09PSd0JyYmcHJlZ19tYXRjaCgnL1xBWzAtOV17MSwxMn1cei8nLCRwYWlyWzFdKSkkdD0oaW50KSRwYWlyWzFdO2lmKCRwYWlyWzBdPT09J3YxJyYmcHJlZ19tYXRjaCgnL1xBW2EtZjAtOV17NjR9XHovJywkcGFpclsxXSkpJHNpZ25hdHVyZXNbXT0kcGFpclsxXTt9CiBpZigkdD09PW51bGx8fGFicygkbm93LSR0KT4zMDB8fCEkc2lnbmF0dXJlcyl0aHJvdyBuZXcgSW52YWxpZEFyZ3VtZW50RXhjZXB0aW9uKCdJbnZhbGlkIHNpZ25hdHVyZS4nKTsKICRleHBlY3RlZD1oYXNoX2htYWMoJ3NoYTI1NicsJHQuJy4nLiRyYXcsJHNlY3JldCk7CiBmb3JlYWNoKCRzaWduYXR1cmVzIGFzICRzaWcpaWYoaGFzaF9lcXVhbHMoJGV4cGVjdGVkLCRzaWcpKXJldHVybjsKIHRocm93IG5ldyBJbnZhbGlkQXJndW1lbnRFeGNlcHRpb24oJ0ludmFsaWQgc2lnbmF0dXJlLicpOwp9CmZ1bmN0aW9uIGdjX3doX2h0dHAoc3RyaW5nICR1cmwsYXJyYXkgJGhlYWRlcnMsc3RyaW5nICRib2R5KTphcnJheSB7CiBpZighZnVuY3Rpb25fZXhpc3RzKCdjdXJsX2luaXQnKSl0aHJvdyBuZXcgUnVudGltZUV4Y2VwdGlvbignSFRUUCB0cmFuc3BvcnQgdW5hdmFpbGFibGUuJyk7CiAkY2E9J0M6L1Byb2dyYW1EYXRhL0dsb2JhbENoYXNlUGFuZWwvcGF5bWVudHMvY2FjZXJ0LnBlbSc7aWYoIWlzX2ZpbGUoJGNhKSl0aHJvdyBuZXcgUnVudGltZUV4Y2VwdGlvbignVExTIGNvbmZpZ3VyYXRpb24gdW5hdmFpbGFibGUuJyk7CiAkY2g9Y3VybF9pbml0KCR1cmwpO2N1cmxfc2V0b3B0X2FycmF5KCRjaCxbQ1VSTE9QVF9QT1NUPT50cnVlLENVUkxPUFRfUE9TVEZJRUxEUz0+JGJvZHksQ1VSTE9QVF9IVFRQSEVBREVSPT4kaGVhZGVycyxDVVJMT1BUX1JFVFVSTlRSQU5TRkVSPT50cnVlLENVUkxPUFRfQ09OTkVDVFRJTUVPVVQ9PjgsQ1VSTE9QVF9USU1FT1VUPT4yNSxDVVJMT1BUX0ZPTExPV0xPQ0FUSU9OPT5mYWxzZSxDVVJMT1BUX1NTTF9WRVJJRllQRUVSPT50cnVlLENVUkxPUFRfU1NMX1ZFUklGWUhPU1Q9PjIsQ1VSTE9QVF9DQUlORk89PiRjYV0pOwogdHJ5eyRyZXNwb25zZT1jdXJsX2V4ZWMoJGNoKTskc3RhdHVzPWN1cmxfZ2V0aW5mbygkY2gsQ1VSTElORk9fUkVTUE9OU0VfQ09ERSk7aWYoJHJlc3BvbnNlPT09ZmFsc2V8fCRzdGF0dXM8MjAwfHwkc3RhdHVzPj0zMDApdGhyb3cgbmV3IFJ1bnRpbWVFeGNlcHRpb24oJ1Byb3ZpZGVyIHZlcmlmaWNhdGlvbiB1bmF2YWlsYWJsZS4nKTskanNvbj1qc29uX2RlY29kZSgkcmVzcG9uc2UsdHJ1ZSw2NCxKU09OX1RIUk9XX09OX0VSUk9SKTtpZighaXNfYXJyYXkoJGpzb24pKXRocm93IG5ldyBSdW50aW1lRXhjZXB0aW9uKCdJbnZhbGlkIHByb3ZpZGVyIHJlc3BvbnNlLicpO3JldHVybiAkanNvbjt9ZmluYWxseXtjdXJsX2Nsb3NlKCRjaCk7fQp9CmZ1bmN0aW9uIGdjX3doX3BheXBhbF92ZXJpZnkoYXJyYXkgJGV2ZW50LGFycmF5ICRzZXJ2ZXIsYXJyYXkgJGNvbmZpZyk6dm9pZCB7CiAkcD0kY29uZmlnWydwYXlwYWwnXT8/W107aWYoZW1wdHkoJHBbJ3dlYmhvb2tfaWQnXSl8fGVtcHR5KCRwWydjbGllbnRfaWQnXSl8fGVtcHR5KCRwWydjbGllbnRfc2VjcmV0J10pKXRocm93IG5ldyBSdW50aW1lRXhjZXB0aW9uKCdSZWNlaXZlciBub3QgY29uZmlndXJlZC4nKTsKICRtYXA9WydhdXRoX2FsZ28nPT4nSFRUUF9QQVlQQUxfQVVUSF9BTEdPJywnY2VydF91cmwnPT4nSFRUUF9QQVlQQUxfQ0VSVF9VUkwnLCd0cmFuc21pc3Npb25faWQnPT4nSFRUUF9QQVlQQUxfVFJBTlNNSVNTSU9OX0lEJywndHJhbnNtaXNzaW9uX3NpZyc9PidIVFRQX1BBWVBBTF9UUkFOU01JU1NJT05fU0lHJywndHJhbnNtaXNzaW9uX3RpbWUnPT4nSFRUUF9QQVlQQUxfVFJBTlNNSVNTSU9OX1RJTUUnXTskdmVyaWZ5PVtdOwogZm9yZWFjaCgkbWFwIGFzICRrZXk9PiRoZWFkZXIpeyR2PSRzZXJ2ZXJbJGhlYWRlcl0/P251bGw7aWYoIWlzX3N0cmluZygkdil8fCR2PT09Jyd8fHN0cmxlbigkdik+NDA5Nil0aHJvdyBuZXcgSW52YWxpZEFyZ3VtZW50RXhjZXB0aW9uKCdNaXNzaW5nIHNpZ25hdHVyZSBoZWFkZXJzLicpOyR2ZXJpZnlbJGtleV09JHY7fQogJGNlcnQ9cGFyc2VfdXJsKCR2ZXJpZnlbJ2NlcnRfdXJsJ10pO2lmKCgkY2VydFsnc2NoZW1lJ10/PycnKSE9PSdodHRwcyd8fCFpbl9hcnJheShzdHJ0b2xvd2VyKCRjZXJ0Wydob3N0J10/PycnKSxbJ2FwaS5wYXlwYWwuY29tJywnYXBpLnNhbmRib3gucGF5cGFsLmNvbScsJ2FwaS1tLnBheXBhbC5jb20nLCdhcGktbS5zYW5kYm94LnBheXBhbC5jb20nXSx0cnVlKXx8aXNzZXQoJGNlcnRbJ3VzZXInXSl8fGlzc2V0KCRjZXJ0WydwYXNzJ10pfHxpc3NldCgkY2VydFsncG9ydCddKSYmJGNlcnRbJ3BvcnQnXSE9PTQ0Myl0aHJvdyBuZXcgSW52YWxpZEFyZ3VtZW50RXhjZXB0aW9uKCdJbnZhbGlkIGNlcnRpZmljYXRlIHJlZmVyZW5jZS4nKTsKICRiYXNlPSRjb25maWdbJ21vZGUnXT09PSd0ZXN0Jz8naHR0cHM6Ly9hcGktbS5zYW5kYm94LnBheXBhbC5jb20nOidodHRwczovL2FwaS1tLnBheXBhbC5jb20nOwogJHRva2VuPWdjX3doX2h0dHAoJGJhc2UuJy92MS9vYXV0aDIvdG9rZW4nLFsnQXV0aG9yaXphdGlvbjogQmFzaWMgJy5iYXNlNjRfZW5jb2RlKCRwWydjbGllbnRfaWQnXS4nOicuJHBbJ2NsaWVudF9zZWNyZXQnXSksJ0NvbnRlbnQtVHlwZTogYXBwbGljYXRpb24veC13d3ctZm9ybS11cmxlbmNvZGVkJ10sJ2dyYW50X3R5cGU9Y2xpZW50X2NyZWRlbnRpYWxzJyk7CiBpZighaXNfc3RyaW5nKCR0b2tlblsnYWNjZXNzX3Rva2VuJ10/P251bGwpfHwkdG9rZW5bJ2FjY2Vzc190b2tlbiddPT09JycpdGhyb3cgbmV3IFJ1bnRpbWVFeGNlcHRpb24oJ0ludmFsaWQgcHJvdmlkZXIgdG9rZW4uJyk7CiAkdmVyaWZ5Wyd3ZWJob29rX2lkJ109JHBbJ3dlYmhvb2tfaWQnXTskdmVyaWZ5Wyd3ZWJob29rX2V2ZW50J109JGV2ZW50OwogJHJlc3VsdD1nY193aF9odHRwKCRiYXNlLicvdjEvbm90aWZpY2F0aW9ucy92ZXJpZnktd2ViaG9vay1zaWduYXR1cmUnLFsnQXV0aG9yaXphdGlvbjogQmVhcmVyICcuJHRva2VuWydhY2Nlc3NfdG9rZW4nXSwnQ29udGVudC1UeXBlOiBhcHBsaWNhdGlvbi9qc29uJ10sanNvbl9lbmNvZGUoJHZlcmlmeSxKU09OX1RIUk9XX09OX0VSUk9SKSk7CiBpZigoJHJlc3VsdFsndmVyaWZpY2F0aW9uX3N0YXR1cyddPz9udWxsKSE9PSdTVUNDRVNTJyl0aHJvdyBuZXcgSW52YWxpZEFyZ3VtZW50RXhjZXB0aW9uKCdJbnZhbGlkIHNpZ25hdHVyZS4nKTsKfQpmdW5jdGlvbiBnY193aF9yZWNlaXB0KHN0cmluZyAkcHJvdmlkZXIsYXJyYXkgJGV2ZW50LHN0cmluZyAkcmF3LHN0cmluZyAkbW9kZSk6dm9pZCB7CiAkaWQ9JGV2ZW50WydpZCddPz9udWxsOyR0eXBlPSRldmVudFskcHJvdmlkZXI9PT0nc3RyaXBlJz8ndHlwZSc6J2V2ZW50X3R5cGUnXT8/bnVsbDsKIGlmKCFpc19zdHJpbmcoJGlkKXx8JGlkPT09Jyd8fHN0cmxlbigkaWQpPjI1NXx8IWlzX3N0cmluZygkdHlwZSl8fHN0cmxlbigkdHlwZSk+MjU1KXRocm93IG5ldyBJbnZhbGlkQXJndW1lbnRFeGNlcHRpb24oJ0ludmFsaWQgZXZlbnQuJyk7CiBpZigkcHJvdmlkZXI9PT0nc3RyaXBlJyYmKCRldmVudFsnbGl2ZW1vZGUnXT8/bnVsbCkhPT0oJG1vZGU9PT0nbGl2ZScpKXRocm93IG5ldyBJbnZhbGlkQXJndW1lbnRFeGNlcHRpb24oJ1dyb25nIGVudmlyb25tZW50LicpOwogJGRpcj0nQzovUHJvZ3JhbURhdGEvR2xvYmFsQ2hhc2VQYW5lbC9wYXltZW50cy9ldmVudHMnO2lmKCFpc19kaXIoJGRpcikpdGhyb3cgbmV3IFJ1bnRpbWVFeGNlcHRpb24oJ1JlY2VpcHQgc3RvcmFnZSB1bmF2YWlsYWJsZS4nKTsKICRwYXRoPSRkaXIuJy8nLmhhc2goJ3NoYTI1NicsJHByb3ZpZGVyLic6Jy4kbW9kZS4nOicuJGlkKS4nLmpzb24nOyRmPWZvcGVuKCRwYXRoLCdjKycpO2lmKCEkZil0aHJvdyBuZXcgUnVudGltZUV4Y2VwdGlvbignUmVjZWlwdCBzdG9yYWdlIHVuYXZhaWxhYmxlLicpOwogdHJ5e2lmKCFmbG9jaygkZixMT0NLX0VYKSl0aHJvdyBuZXcgUnVudGltZUV4Y2VwdGlvbignUmVjZWlwdCBsb2NrIHVuYXZhaWxhYmxlLicpOyRvbGQ9c3RyZWFtX2dldF9jb250ZW50cygkZik7aWYoJG9sZCE9PScnKXtqc29uX2RlY29kZSgkb2xkLHRydWUsMTYsSlNPTl9USFJPV19PTl9FUlJPUik7cmV0dXJuO30KICRyZWNvcmQ9Wydwcm92aWRlcic9PiRwcm92aWRlciwnbW9kZSc9PiRtb2RlLCdldmVudF9pZCc9PiRpZCwnZXZlbnRfdHlwZSc9PiR0eXBlLCdyZWNlaXZlZF9hdCc9PmdtZGF0ZSgnYycpLCdib2R5X3NoYTI1Nic9Pmhhc2goJ3NoYTI1NicsJHJhdyksJ3N0YXR1cyc9Pid2ZXJpZmllZF9yZWNlaXB0X29ubHknLCdjYXNoX2NyZWRpdGVkJz0+ZmFsc2VdOyRqc29uPWpzb25fZW5jb2RlKCRyZWNvcmQsSlNPTl9USFJPV19PTl9FUlJPUik7cmV3aW5kKCRmKTtpZihmd3JpdGUoJGYsJGpzb24pIT09c3RybGVuKCRqc29uKXx8IWZmbHVzaCgkZikpdGhyb3cgbmV3IFJ1bnRpbWVFeGNlcHRpb24oJ1JlY2VpcHQgd3JpdGUgZmFpbGVkLicpO31maW5hbGx5e2Zsb2NrKCRmLExPQ0tfVU4pO2ZjbG9zZSgkZik7fQp9CmZ1bmN0aW9uIGdjX3doX3J1bihzdHJpbmcgJHByb3ZpZGVyKTpuZXZlciB7CiBoZWFkZXIoJ0NvbnRlbnQtVHlwZTogYXBwbGljYXRpb24vanNvbicpO2hlYWRlcignQ2FjaGUtQ29udHJvbDogbm8tc3RvcmUnKTsKIHRyeXskYz1nY193aF9jb25maWcoKTskbWV0aG9kPSRfU0VSVkVSWydSRVFVRVNUX01FVEhPRCddPz8nJztpZigkbWV0aG9kPT09J0dFVCcpe2VjaG8ganNvbl9lbmNvZGUoWydyZWNlaXZlcic9PiRwcm92aWRlciwnbW9kZSc9PiRjWydtb2RlJ10sJ2NvbmZpZ3VyZWQnPT4hZW1wdHkoJGNbJHByb3ZpZGVyXVskcHJvdmlkZXI9PT0nc3RyaXBlJz8nd2ViaG9va19zZWNyZXQnOid3ZWJob29rX2lkJ10pLCdjaGVja291dF9lbmFibGVkJz0+ZmFsc2VdKTtleGl0O30KIGlmKCRtZXRob2QhPT0nUE9TVCcpe2h0dHBfcmVzcG9uc2VfY29kZSg0MDUpO2hlYWRlcignQWxsb3c6IEdFVCwgUE9TVCcpO2VjaG8gJ3siZXJyb3IiOiJtZXRob2Rfbm90X2FsbG93ZWQifSc7ZXhpdDt9CiBpZigoaW50KSgkX1NFUlZFUlsnQ09OVEVOVF9MRU5HVEgnXT8/MCk+MTA0ODU3Nil0aHJvdyBuZXcgSW52YWxpZEFyZ3VtZW50RXhjZXB0aW9uKCdQYXlsb2FkIHRvbyBsYXJnZS4nKTskcmF3PWZpbGVfZ2V0X2NvbnRlbnRzKCdwaHA6Ly9pbnB1dCcsZmFsc2UsbnVsbCwwLDEwNDg1NzcpO2lmKCFpc19zdHJpbmcoJHJhdyl8fHN0cmxlbigkcmF3KT4xMDQ4NTc2KXRocm93IG5ldyBJbnZhbGlkQXJndW1lbnRFeGNlcHRpb24oJ0ludmFsaWQgcGF5bG9hZC4nKTsKICRldmVudD1qc29uX2RlY29kZSgkcmF3LHRydWUsNjQsSlNPTl9USFJPV19PTl9FUlJPUik7aWYoIWlzX2FycmF5KCRldmVudCkpdGhyb3cgbmV3IEludmFsaWRBcmd1bWVudEV4Y2VwdGlvbignSW52YWxpZCBldmVudC4nKTsKIGlmKCRwcm92aWRlcj09PSdzdHJpcGUnKWdjX3doX3N0cmlwZV92ZXJpZnkoJHJhdywkX1NFUlZFUlsnSFRUUF9TVFJJUEVfU0lHTkFUVVJFJ10/PycnLCRjWydzdHJpcGUnXVsnd2ViaG9va19zZWNyZXQnXT8/JycsdGltZSgpKTtlbHNlIGdjX3doX3BheXBhbF92ZXJpZnkoJGV2ZW50LCRfU0VSVkVSLCRjKTsKIGdjX3doX3JlY2VpcHQoJHByb3ZpZGVyLCRldmVudCwkcmF3LCRjWydtb2RlJ10pO2VjaG8gJ3sicmVjZWl2ZWQiOnRydWUsImNhc2hfY3JlZGl0ZWQiOmZhbHNlfSc7ZXhpdDsKIH1jYXRjaChJbnZhbGlkQXJndW1lbnRFeGNlcHRpb258SnNvbkV4Y2VwdGlvbil7aHR0cF9yZXNwb25zZV9jb2RlKDQwMCk7ZWNobyAneyJlcnJvciI6ImludmFsaWRfZXZlbnQifSc7ZXhpdDt9Y2F0Y2goVGhyb3dhYmxlKXtodHRwX3Jlc3BvbnNlX2NvZGUoNTAzKTtlY2hvICd7ImVycm9yIjoicmVjZWl2ZXJfbm90X3JlYWR5In0nO2V4aXQ7fQp9Cg==", "payments/stripe-webhook.php": "PD9waHAKZGVjbGFyZShzdHJpY3RfdHlwZXM9MSk7CnJlcXVpcmVfb25jZSBkaXJuYW1lKF9fRElSX18pLicvaW5jbHVkZXMvcGF5bWVudHMtd2ViaG9vay5waHAnOwpnY193aF9ydW4oJ3N0cmlwZScpOwo=", "payments/paypal-webhook.php": "PD9waHAKZGVjbGFyZShzdHJpY3RfdHlwZXM9MSk7CnJlcXVpcmVfb25jZSBkaXJuYW1lKF9fRElSX18pLicvaW5jbHVkZXMvcGF5bWVudHMtd2ViaG9vay5waHAnOwpnY193aF9ydW4oJ3BheXBhbCcpOwo="}
'@|ConvertFrom-Json
foreach($item in $payload.PSObject.Properties){
 $path=Join-Path $root $item.Name
 $bytes=[Convert]::FromBase64String([string]$item.Value)
 if(Test-Path -LiteralPath $path){
  $old=[Convert]::ToBase64String([IO.File]::ReadAllBytes($path))
  if($old -ne [string]$item.Value){throw ('Arquivo diferente ja existe e foi preservado: '+$item.Name)}
 }else{
  New-Item -ItemType Directory -Path ([IO.Path]::GetDirectoryName($path)) -Force|Out-Null
  $temp=$path+'.install.php';[IO.File]::WriteAllBytes($temp,$bytes)
  & 'C:\php\php.exe' -l $temp
  $lint=$LASTEXITCODE
  if($lint -ne 0){Remove-Item -LiteralPath $temp -Force;throw 'Validacao PHP falhou.'}
  Move-Item -LiteralPath $temp -Destination $path
 }
}
$events=Join-Path $private 'events'
New-Item -ItemType Directory -Path $events -Force|Out-Null
& icacls.exe $events /grant 'IIS AppPool\GlobalChasePainel:(OI)(CI)M'|Out-Null
if($LASTEXITCODE -ne 0){throw 'Nao foi possivel permitir gravacao dos recibos.'}
$ca=Join-Path $private 'cacert.pem'
if(!(Test-Path -LiteralPath $ca)){Invoke-WebRequest -UseBasicParsing -Uri 'https://curl.se/ca/cacert.pem' -OutFile $ca -TimeoutSec 30}
$probeName='payments-check-'+[guid]::NewGuid().ToString('N')+'.php'
$probe='C:\GlobalChasePainel-v0.2.0\'+$probeName
$probeCode=@'
<?php
ini_set('display_errors','0');
header('Content-Type: application/json');
require __DIR__.'/GlobalChase/includes/db.php';
$r=['curl'=>extension_loaded('curl'),'cash_source'=>gc_config()['game']['cash_source'],'cash_schema'=>[]];
try{$r['cash_schema']=db()->query("SELECT OBJECT_NAME(c.object_id) AS table_name,c.name AS column_name,TYPE_NAME(c.user_type_id) AS data_type FROM sys.columns c WHERE c.object_id IN(OBJECT_ID('dbo.CashUsers'),OBJECT_ID('dbo.VCGAVirtualCash')) ORDER BY table_name,c.column_id")->fetchAll(PDO::FETCH_ASSOC);}catch(Throwable){$r['cash_schema']='unavailable';}
echo json_encode($r);
'@
try{
 [IO.File]::WriteAllText($probe,$probeCode,$utf8)
 $audit=(Invoke-WebRequest -UseBasicParsing -Uri ('http://127.0.0.1:8089/'+$probeName) -TimeoutSec 20).Content|ConvertFrom-Json
 Write-Host ('AUDITORIA: '+($audit|ConvertTo-Json -Depth 8 -Compress))
 if(!$audit.curl){throw 'Extensao PHP curl nao carregada no IIS. Nenhum webhook foi criado nas contas; envie esta mensagem.'}
}finally{Remove-Item -LiteralPath $probe -Force -ErrorAction SilentlyContinue}
$stripeUrl='https://gblprivategames.com/GlobalChase/payments/stripe-webhook.php'
$paypalUrl='https://gblprivategames.com/GlobalChase/payments/paypal-webhook.php'
foreach($url in @($stripeUrl,$paypalUrl)){
 $status=Invoke-RestMethod -Method Get -Uri $url -TimeoutSec 20
 if($status.mode -ne 'test' -or $status.checkout_enabled){throw 'Receptor publico diferente do esperado.'}
}
$backup=Join-Path $private ('config.before-webhooks-'+[DateTime]::UtcNow.ToString('yyyyMMdd-HHmmss')+'.json')
Copy-Item -LiteralPath $configPath -Destination $backup
function Save-Config {$config.enabled=$false;[IO.File]::WriteAllText($configPath,($config|ConvertTo-Json -Depth 20),$utf8)}
if(!$config.stripe.webhook_secret){
 try{
  $list=Invoke-RestMethod -Uri 'https://api.stripe.com/v1/webhook_endpoints?limit=100' -Headers @{Authorization=('Bearer '+$config.stripe.secret_key)} -TimeoutSec 30
  if(@($list.data|Where-Object{$_.url -eq $stripeUrl}).Count){throw 'existing_endpoint'}
  $body='url='+[Uri]::EscapeDataString($stripeUrl)+'&enabled_events%5B%5D=checkout.session.completed&enabled_events%5B%5D=checkout.session.async_payment_succeeded&enabled_events%5B%5D=checkout.session.async_payment_failed&enabled_events%5B%5D=checkout.session.expired'
  $endpoint=Invoke-RestMethod -Method Post -Uri 'https://api.stripe.com/v1/webhook_endpoints' -Headers @{Authorization=('Bearer '+$config.stripe.secret_key)} -ContentType 'application/x-www-form-urlencoded' -Body $body -TimeoutSec 30
  if(!$endpoint.secret -or $endpoint.livemode){throw 'invalid_endpoint'}
  $config.stripe.webhook_secret=$endpoint.secret
  $config.stripe|Add-Member -NotePropertyName webhook_id -NotePropertyValue $endpoint.id -Force
  Save-Config
 }catch{throw 'Stripe: nao foi possivel concluir a configuracao automatica. Pode existir um endpoint anterior. As chaves nao foram exibidas; envie somente esta mensagem.'}
}
Write-Host 'STRIPE TESTE: endpoint e assinatura configurados.'
if(!$config.paypal.webhook_id){
 try{
  $basic=[Convert]::ToBase64String([Text.Encoding]::UTF8.GetBytes($config.paypal.client_id+':'+$config.paypal.client_secret))
  $token=Invoke-RestMethod -Method Post -Uri 'https://api-m.sandbox.paypal.com/v1/oauth2/token' -Headers @{Authorization=('Basic '+$basic)} -ContentType 'application/x-www-form-urlencoded' -Body 'grant_type=client_credentials' -TimeoutSec 30
  $headers=@{Authorization=('Bearer '+$token.access_token)}
  $list=Invoke-RestMethod -Uri 'https://api-m.sandbox.paypal.com/v1/notifications/webhooks' -Headers $headers -TimeoutSec 30
  $endpoint=@($list.webhooks|Where-Object{$_.url -eq $paypalUrl})|Select-Object -First 1
  if(!$endpoint){
   $body=@{url=$paypalUrl;event_types=@(@{name='PAYMENT.CAPTURE.COMPLETED'},@{name='PAYMENT.CAPTURE.REFUNDED'},@{name='PAYMENT.CAPTURE.REVERSED'},@{name='PAYMENT.CAPTURE.DENIED'},@{name='CHECKOUT.ORDER.APPROVED'})}|ConvertTo-Json -Depth 6
   $endpoint=Invoke-RestMethod -Method Post -Uri 'https://api-m.sandbox.paypal.com/v1/notifications/webhooks' -Headers $headers -ContentType 'application/json' -Body $body -TimeoutSec 30
  }
  if(!$endpoint.id){throw 'invalid_endpoint'}
  $config.paypal.webhook_id=$endpoint.id
  Save-Config
 }catch{throw 'PayPal Sandbox: nao foi possivel concluir a configuracao do webhook. Stripe ja configurada foi preservada; envie somente esta mensagem.'}
}
Write-Host 'PAYPAL SANDBOX: endpoint e verificacao configurados.'
foreach($url in @($stripeUrl,$paypalUrl)){
 $status=Invoke-RestMethod -Uri $url -TimeoutSec 20
 if(!$status.configured){throw 'Um receptor ainda nao confirmou sua configuracao.'}
}
Write-Host 'WEBHOOKS DE TESTE PRONTOS.'
Write-Host 'Os receptores verificam assinaturas e registram recibos privados. Ainda nao criam compras nem entregam Cash.'
Write-Host 'Envie as mensagens e a linha AUDITORIA. Nao envie arquivos privados.'
