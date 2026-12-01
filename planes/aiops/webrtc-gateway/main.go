package main

import (
	"encoding/json"
	"log"
	"net/http"
	"os"
	"time"

	"github.com/pion/webrtc/v4"
)

type OfferRequest struct {
	SDP string `json:"sdp"`
}

type AnswerResponse struct {
	SDP  string `json:"sdp"`
	Type string `json:"type"`
}

func main() {
	addr := os.Getenv("WEBRTC_LISTEN_ADDR")
	if addr == "" {
		addr = "127.0.0.1:8443"
	}

	mux := http.NewServeMux()
	mux.HandleFunc("/healthz", func(w http.ResponseWriter, _ *http.Request) {
		w.Header().Set("Content-Type", "application/json")
		_ = json.NewEncoder(w).Encode(map[string]any{
			"status":  "ok",
			"service": "webrtc-gateway",
			"ts":      time.Now().UTC().Format(time.RFC3339),
		})
	})

	mux.HandleFunc("/rtc/offer", func(w http.ResponseWriter, r *http.Request) {
		if r.Method != http.MethodPost {
			http.Error(w, "method not allowed", http.StatusMethodNotAllowed)
			return
		}
		var req OfferRequest
		if err := json.NewDecoder(r.Body).Decode(&req); err != nil || req.SDP == "" {
			http.Error(w, "invalid SDP offer payload", http.StatusBadRequest)
			return
		}

		peerConnection, err := webrtc.NewPeerConnection(webrtc.Configuration{})
		if err != nil {
			http.Error(w, "failed to create WebRTC peer connection", http.StatusInternalServerError)
			return
		}

		peerConnection.OnDataChannel(func(dc *webrtc.DataChannel) {
			dc.OnMessage(func(msg webrtc.DataChannelMessage) {
				_ = dc.SendText("ACK:" + string(msg.Data))
			})
		})

		offer := webrtc.SessionDescription{
			Type: webrtc.SDPTypeOffer,
			SDP:  req.SDP,
		}
		if err := peerConnection.SetRemoteDescription(offer); err != nil {
			_ = peerConnection.Close()
			http.Error(w, "invalid remote SDP offer", http.StatusBadRequest)
			return
		}

		answer, err := peerConnection.CreateAnswer(nil)
		if err != nil {
			_ = peerConnection.Close()
			http.Error(w, "failed to create SDP answer", http.StatusInternalServerError)
			return
		}

		gatherComplete := webrtc.GatheringCompletePromise(peerConnection)
		if err := peerConnection.SetLocalDescription(answer); err != nil {
			_ = peerConnection.Close()
			http.Error(w, "failed to set local SDP description", http.StatusInternalServerError)
			return
		}
		<-gatherComplete

		w.Header().Set("Content-Type", "application/json")
		_ = json.NewEncoder(w).Encode(AnswerResponse{
			SDP:  peerConnection.LocalDescription().SDP,
			Type: peerConnection.LocalDescription().Type.String(),
		})
	})

	log.Printf("NativeSBox WebRTC gateway listening on http://%s", addr)
	if err := http.ListenAndServe(addr, mux); err != nil {
		log.Fatalf("webrtc-gateway exited: %v", err)
	}
}
