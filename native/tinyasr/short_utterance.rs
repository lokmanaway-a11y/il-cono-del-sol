// Il Cono del Sol extension to tinyASR (Apache-2.0): the game already
// segments short utterances, so it may retry a clip without a second VAD.
impl Models {
    pub fn sol_decode_utterance(&self, pcm: &[f32], lang: &str) -> Result<String, String> {
        let language = self.one_lang(lang)?;
        let mut audio = pcm.to_vec();
        audio.resize(audio.len() + (SAMPLE_RATE / 4) as usize, 0.0);
        Ok(self.with_threads(|| {
            let tokens = self.asr.full(&audio, language, DEFAULT_BEAM, false, None);
            text::words(&self.asr.pieces, &tokens, 0.0)
                .into_iter()
                .map(|word| word.w)
                .collect::<Vec<_>>()
                .join(" ")
        }))
    }
}
