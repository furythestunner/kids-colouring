# Music and effect sources

- Model: Stable Audio 3 Medium (open weights, Stability AI Community License; free under 1M USD yearly revenue,
  we own the outputs). Run on Balazs's PC (CPU, about 1.5 min for 90 s of music).
- Tunes: "Boci boci tarka" (Hungarian folk) and "Twinkle Twinkle Little Star" (old tune) are public domain. The
  melody came from notes we wrote; the model gave the instrument sound. All other tracks are original model output.
- App tracks music1 to music18 = soft_d_feltpiano, hosszu__kalimba_1, boci_fuvola_5, soft_e_harp, hosszu__fuvola_1,
  twinkle_kalimba_5, soft_h_guitar, hosszu__kalimba_2, boci_kalimba_7, soft_g_kalimba, hosszu__fuvola_2,
  twinkle_fuvola_7, hosszu__kalimba_3, hosszu__fuvola_3, boci_kalimba_5, boci_fuvola_7, twinkle_kalimba_7,
  twinkle_fuvola_5 (AAC 96 kbps, loudness -15.5 LUFS, 1.5 s fade in, 3 s fade out).
- 2026-12-29: music9, 12, 15, 16, 17 and 18 are out of the app (the same two tunes on other instruments; still in git
  history). New music comes from ElevenLabs: `tools/elevenlabs_music/`, `tools/publish_music.py`, files only in the private
  themes repo.
- Effects: tap=koppanas_1, erase=first 0.3 s of radir_1, scrub (eraser and spray loop)=radir_1 0.15 to 0.95 s with a 0.1 s crossfade loop, undo=visszavonas_1, twinkle=siker_1 (mono wav, 3 dB quieter).
  Page-turn (lapozas) is not used. Originals are in git history (folder music-incoming, first commit of this work).
